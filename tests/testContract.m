function tests = testContract
%TESTCONTRACT API contract tests for the shAnalysis v2 toolbox.
%
%   Verifies the *interface*, independent of numerics: every documented
%   error path throws its documented identifier, value objects are
%   immutable (methods return new objects, originals untouched), output
%   dimensions match the documented contracts, and the compat/ wrappers
%   remain signature-identical to shLowLevel internals.
%
%   Run:  results = runtests('testContract');
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

tests = functiontests(localfunctions);
end

% ---------------------------------------------------------------- fixture
function setupOnce(tc)
here = fileparts(mfilename('fullpath'));
root = fileparts(here);
addpath(root);
tc.TestData.root = root;
tc.TestData.dataDir = shxTestDataDir();
shLowLevel.legendreCached('clear');
end

function g = randomField(nmax, epoch)
rng(42);
C = tril(randn(nmax+1)) * 1e-9; S = tril(randn(nmax+1), -1) * 1e-9;
C(1,1) = 1;
g = shCoefficients(C, S, GM = 3.986004415e14, R = 6.3781363e6, ...
    Epoch = epoch, ProductType = "GSM");
end

function ts = randomSeries(nmax, T)
arr = shCoefficients.empty(0, 1);
for k = 1:T
    arr(k,1) = randomField(nmax, 2020 + (k-1)/12);
end
ts = shSeries(arr);
end

% ----------------------------------------------------- shCoefficients IDs
function testConstructorBadInput(tc)
verifyError(tc, @() shCoefficients(ones(3,4), ones(3,4)), ...
    'shCoefficients:shCoefficients:badInput');                      % non-square
verifyError(tc, @() shCoefficients(ones(3), ones(4)), ...
    'shCoefficients:shCoefficients:badInput');                      % C/S size differ
verifyError(tc, @() shCoefficients(ones(3), ones(3), SigmaC = ones(4)), ...
    'shCoefficients:shCoefficients:badInput');
verifyError(tc, @() shCoefficients(ones(3), ones(3), SigmaS = ones(4)), ...
    'shCoefficients:shCoefficients:badInput');
end

function testTruncationAndIndexIDs(tc)
g = randomField(10, 2020);
verifyError(tc, @() g.truncate(11), 'shCoefficients:truncate:badTruncation');
verifyError(tc, @() g.setCoefficient(11, 0, 1, NaN), 'shCoefficients:setCoefficient:badIndex');
verifyError(tc, @() g.setCoefficient(2, 3, 1, 1), 'shCoefficients:setCoefficient:badIndex');
end

function testPairCheckIDs(tc)
a = randomField(10, 2020.0);
b = randomField(12, 2020.0);
verifyError(tc, @() a - b, 'shCoefficients:operands:sizeMismatch');
c = shCoefficients(a.C, a.S, GM = a.GM * 1.001, R = a.R, Epoch = 2020);
verifyError(tc, @() a - c, 'shCoefficients:operands:constantsMismatch');
d = randomField(10, 2021.0);        % plus enforces epoch agreement
verifyError(tc, @() a + d, 'shCoefficients:operands:epochMismatch');
end

function testMinusDoesNotEnforceEpochAgreement(tc)
% The other half of testPairCheckIDs, and the one non-obvious claim the
% A21 help blocks make: plus calls checkEpochs, minus does NOT. A
% difference between two months has no single epoch, so minus sets
% epoch = NaN instead of refusing. Documented in both help blocks; until
% v4.0.3 only the plus half was pinned, so a stray checkEpochs call in
% minus would have passed every test.
a = randomField(10, 2020.0);
d = randomField(10, 2021.0);
out = a - d;                        % must NOT raise
verifyClass(tc, out, 'shCoefficients');
verifyTrue(tc, isnan(out.epoch), ...
    'A difference carries no epoch, so minus must set it to NaN.');
end

function testTN14IDs(tc)
tnFile = writeSyntheticTN14(tc);
g0 = randomField(10, NaN);
verifyError(tc, @() g0.applyTN14(tnFile), 'shCoefficients:applyTN14:noEpoch');
g1 = randomField(10, 2035.0);       % far outside table
verifyError(tc, @() g1.applyTN14(tnFile), 'shCoefficients:applyTN14:epochNotInTable');
g2 = randomField(10, 2020.13);      % nearest row has NaN C30
verifyError(tc, @() g2.applyTN14(tnFile, ReplaceC30 = "always"), ...
    'shCoefficients:applyTN14:noC30');
verifyError(tc, @() shLowLevel.readTN14(fullfile(tempdir, 'no_such_file.txt')), ...
    'shLowLevel:readTN14:fileNotFound');
end

function testCrossoverNoSigmasID(tc)
g = randomField(10, 2020);          % constructed without sigmas
verifyError(tc, @() g.crossover(), 'shCoefficients:crossover:noSigmas');
end

function testSynthesisIDs(tc)
g = randomField(10, 2020);
verifyError(tc, ...
    @() g.synthesis(-80:10:80, 0:10:350, Quantity = "ewh"), ...
    'shLowLevel:kernelFactors:missingLoveNumbers');
verifyError(tc, ...
    @() shLowLevel.shSynthesis(g.C, g.S, g.GM, g.R, 0, 0, 'Quantity', 'nonsense'), ...
    'shLowLevel:kernelFactors:badQuantity');
end

function testDeformationIDs(tc)
% shSynthesisDeformation raised shSynthesis:* identifiers until v3.33.1,
% so a caller could not catch by owner (HANDOVER.md A3). These are the
% identifiers it owns; the ERRORS block of the file documents the same two.
g = randomField(10, 2020);
z = zeros(11, 1);
verifyError(tc, ...
    @() shLowLevel.shSynthesisDeformation(g.C, g.S(:, 1:end-1), g.R, ...
        0, 0, kn = z, hn = z, ln = z), ...
    'shLowLevel:shSynthesisDeformation:badInput');
verifyError(tc, ...
    @() shLowLevel.shSynthesisDeformation(g.C, g.S, g.R, 0, 0, ...
        kn = z(1:3), hn = z, ln = z), ...
    'shLowLevel:shSynthesisDeformation:missingLoveNumbers');
verifyError(tc, ...
    @() shLowLevel.shSynthesisDeformation(g.C, g.S, g.R, [0 10], 0, ...
        kn = z, hn = z, ln = z, Mode = "points"), ...
    'shLowLevel:shSynthesisDeformation:badInput');
% shCoefficients.deformation is a thin delegate: the identifier must
% reach the caller unchanged, not be re-wrapped by the class
verifyError(tc, @() g.deformation(0, 0, kn = z(1:3), hn = z, ln = z), ...
    'shLowLevel:shSynthesisDeformation:missingLoveNumbers');
end

function testReadIDs(tc)
verifyError(tc, @() shCoefficients.read(fullfile(tempdir, 'no_such_file.gfc')), ...
    'shLowLevel:shReadGFC:fileNotFound');
end

% ---------------------------------------------------------- shSeries IDs
function testSeriesConstructionIDs(tc)
verifyError(tc, @() shSeries(rand(3,3,4)), 'shSeries:shSeries:badInput');   % no Epochs
verifyError(tc, @() shSeries(rand(3,3,4), Ss = rand(3,3,4), ...
    Epochs = [1 2 3]), 'shSeries:shSeries:badInput');                       % T mismatch
a = randomField(8, 2020.0); b = randomField(10, 2020.1);
verifyError(tc, @() shSeries([a; b]), 'shSeries:shSeries:sizeMismatch');
c = shCoefficients(a.C, a.S, GM = a.GM, R = a.R * 1.01, Epoch = 2020.1);
verifyError(tc, @() shSeries([a; c]), 'shSeries:shSeries:constantsMismatch');
end

function testSeriesMethodIDs(tc)
ts = randomSeries(8, 8);
verifyError(tc, @() ts.at(9), 'shSeries:at:badIndex');
verifyError(tc, @() ts.basinAverage(ones(3, 1)), 'shSeries:basinAverage:badBasis');
verifyError(tc, @() ts.basinAverage(ones(3, 1), Deconvolve = true), ...
    'shSeries:basinAverage:missingOp');
verifyError(tc, @() shSeries.read(fullfile(tempdir, 'zz_no_such_*.gfc')), ...
    'shSeries:read:noFiles');

short = randomSeries(8, 3);
verifyError(tc, @() short.climatology(), 'shSeries:climatology:tooFewEpochs');

nanEp = shSeries(ts.Cs, Ss = ts.Ss, Epochs = [NaN, 2:8], ...
    GM = ts.GM, R = ts.R);
verifyError(tc, @() nanEp.climatology(), 'shSeries:climatology:noEpoch');
verifyError(tc, @() nanEp.filter("tvANS"), 'shSeries:filter:noEpoch');

Cs = ts.Cs; Cs(2,1,3) = NaN;
nanTs = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs, GM = ts.GM, R = ts.R);
verifyError(tc, @() nanTs.destripe(), 'shSeries:stack:nanInSeries');
end

function testRestoreIDs(tc)
gsm = randomSeries(8, 6);
gad = randomSeries(10, 6);
verifyError(tc, @() gsm.restore(gad), 'shSeries:restore:sizeMismatch');
gad8 = gsm.truncate(8);             % same nmax, but shift epochs far away
shifted = shSeries(gad8.Cs, Ss = gad8.Ss, Epochs = gad8.epochs + 5, ...
    GM = gad8.GM, R = gad8.R, ProductType = "GAD");
verifyError(tc, @() gsm.restore(shifted), 'shSeries:restore:epochMismatch');
end

% ----------------------------------------------------------- immutability
function testImmutability(tc)
g = randomField(20, 2020);
C0 = g.C; S0 = g.S; h0 = g.history;
g2 = g.destripe(MinOrder = 4); %#ok<NASGU>
g3 = g.gaussian(300);          %#ok<NASGU>
g4 = g.truncate(10);           %#ok<NASGU>
verifyEqual(tc, g.C, C0); verifyEqual(tc, g.S, S0);
verifyEqual(tc, g.history, h0);

ts = randomSeries(8, 6);
Cs0 = ts.Cs;
ts2 = ts.gaussian(500); %#ok<NASGU>
verifyEqual(tc, ts.Cs, Cs0);
end

function testFluentHistory(tc)
g = randomField(20, 2020);
g2 = g.destripe().gaussian(300).truncate(15);
verifyClass(tc, g2, 'shCoefficients');
verifyEqual(tc, numel(g2.history), numel(g.history) + 3);
verifySubstring(tc, char(g2.history(end)), 'truncate');
end

% ------------------------------------------------------------- dimensions
function testOutputDimensions(tc)
g = randomField(15, 2020);
lat = -60:5:60; lon = 0:5:355;
[grid, latO, lonO] = g.synthesis(lat, lon);
verifySize(tc, grid, [numel(lat), numel(lon)]);
verifyEqual(tc, latO(:)', lat); verifyEqual(tc, lonO(:)', lon);

spec = g.degreeRMS;
n = (spec.degree(1):spec.degree(end))';
verifyEqual(tc, numel(spec.degRMS), numel(n));
verifyEqual(tc, numel(spec.degAmplitude), numel(n));

idx = shLowLevel.shIndex(g.nmax, Nmin = 2);
x = g.vec(idx);
verifySize(tc, x, [idx.P, 1]);
g5 = shCoefficients.fromVec(x, idx, g);
verifyEqual(tc, g5.C(3:end, :), g.C(3:end, :), AbsTol = 0);

ts = randomSeries(8, 10);
[clim, resid] = ts.climatology();
verifyClass(tc, clim, 'shClimatology');
verifyEqual(tc, resid.nEpochs, 10);
m = ts.mean;
verifyClass(tc, m, 'shCoefficients');
verifySize(tc, m.C, size(ts.Cs(:, :, 1)));
end

% ------------------------------------------------- compat wrapper contract
% ----------------------------------------------------------------- helper
function f = writeSyntheticTN14(tc)
% Minimal TN-14-like table: 2 months; second month has no C30 (NaN).
f = fullfile(tempdir, 'tn14_contract.txt');
fid = fopen(f, 'w');
fprintf(fid, 'Product: synthetic TN-14 for contract tests\n');
fprintf(fid, 'end of header ===========================\n');
% MJD start, frac yr start, C20, dC20*1e10, sigC20*1e10, C30, dC30*1e10,
% sigC30*1e10, MJD end, frac yr end   (10-column TN-14 layout)
% -> mid-epochs 2020.0417 and 2020.1250
fprintf(fid, ['58849.0 2020.0000 -4.841694e-04 0.5 0.3 ' ...
    '-9.571e-07 0.4 0.2 58880.0 2020.0833\n']);
fprintf(fid, ['58880.0 2020.0833 -4.841700e-04 0.6 0.3 ' ...
    'NaN NaN NaN 58909.0 2020.1666\n']);
fclose(fid);
tc.addTeardown(@() delete(f));
end

% =================================================================== v2.1
function testAnalysisBadInputID(testCase)
verifyError(testCase, @() shLowLevel.shAnalysisGrid(ones(3,4), 1:5, 1:4, 2), ...
    'shLowLevel:shAnalysisGrid:badInput');
end

function testAnalysisBadGridID(testCase)
% non-uniform longitude must be rejected by the rings method
g = ones(8, 10);
lat = linspace(-60, 60, 8);
lon = [0 30 70 100 140 180 220 260 300 340];
verifyError(testCase, ...
    @() shLowLevel.shAnalysisGrid(g, lat, lon, 2, Method = "rings"), ...
    'shLowLevel:shAnalysisGrid:badGrid');
end

function testAnalysisAliasedGridID(testCase)
% nlon <= 2*nmax aliases orders
g = ones(20, 10); lat = linspace(-80, 80, 20); lon = (0:9)*36;
verifyError(testCase, @() shLowLevel.shAnalysisGrid(g, lat, lon, 6, Method = "rings"), ...
    'shLowLevel:shAnalysisGrid:badGrid');
end

function testSynthesisBadMethodID(testCase)
C = zeros(3); S = zeros(3);
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, 1, 1, 0, [0 10 50], ...
    'Method', 'fft'), 'shLowLevel:shSynthesis:badMethod');
end

function testReadTN13ErrorIDs(testCase)
verifyError(testCase, @() shLowLevel.readTN13('/nonexistent/tn13.txt'), ...
    'shLowLevel:readTN13:fileNotFound');
f = [tempname '.txt'];
fid = fopen(f, 'w'); fprintf(fid, 'header only\nno data here\n'); fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.readTN13(f), 'shLowLevel:readTN13:noData');
end

function testReadSINEXErrorIDs(testCase)
verifyError(testCase, @() shLowLevel.readSINEX('/nonexistent/x.snx'), ...
    'shLowLevel:readSINEX:fileNotFound');
f = [tempname '.snx'];
fid = fopen(f, 'w'); fprintf(fid, '%%=SNX 2.02\n+SOME/BLOCK\n-SOME/BLOCK\n%%ENDSNX\n'); fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:noData');
end

function testEvalGFCTEpochOutsideID(testCase)
f = [tempname '.gfc'];
fid = fopen(f, 'w');
fprintf(fid, ['product_type gravity_field\nmodelname T2\n' ...
    'earth_gravity_constant 3.986004415E+14\nradius 6378136.3\n' ...
    'max_degree 2\nformat icgem2.0\nend_of_head ====\n' ...
    'gfct 2 0 -4.84e-4 0.0 0 0 20100101 20150101\n']);
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
model = shLowLevel.shReadGFC(f);
verifyError(testCase, @() shLowLevel.shEvalGFCT(model, 2020.0), ...
    'shLowLevel:shEvalGFCT:epochOutside');
end

function testTvANSBlocksUnavailableID(testCase)
idx = shLowLevel.shIndex(4);
X = randn(idx.P, 12); t = 2002 + (0:11)'/12;
verifyError(testCase, @() shLowLevel.tvANSFilter(X, t, idx, Blocks = 'on', ...
    Constraints = ones(idx.P, 1)), 'shLowLevel:tvANSFilter:blocksUnavailable');
end

function testNoiseCovNotBlockDiagonalID(testCase)
% external NoiseCov on Blocks='on' must be block-diagonal in the
% (order, C/S, parity) partition; Blocks='auto' falls back quietly
rng(30);
idx = shLowLevel.shIndex(4);
X = randn(idx.P, 12); t = 2002 + (0:11)'/12;
Nfull = eye(idx.P) + 0.3 * ones(idx.P);          % dense: NOT block-diag
verifyError(testCase, @() shLowLevel.tvANSFilter(X, t, idx, Blocks = 'on', ...
    NoiseCov = Nfull), 'shLowLevel:buildNoiseCov:notBlockDiagonal');
[Xf, op] = shLowLevel.tvANSFilter(X, t, idx, Blocks = 'auto', NoiseCov = Nfull);
verifyTrue(testCase, all(isfinite(Xf(:))));
verifyEqual(testCase, op.layout, 'full');        % fell back to full path
% a DIAGONAL external N is block-diagonal under any partition: block
% path engages
[~, op2] = shLowLevel.tvANSFilter(X, t, idx, Blocks = 'on', NoiseCov = eye(idx.P));
verifyEqual(testCase, op2.layout, 'blocks');
end

function testSelectBadInputID(testCase)
n1 = 3; T = 5;
ts = shSeries(zeros(n1,n1,T), Ss = zeros(n1,n1,T), Epochs = 2002+(0:T-1)');
verifyError(testCase, @() ts.select([0 7 9]), 'shSeries:select:badInput');
end

function testClimatologyPeriodicBadIndexID(testCase)
T = 24; n1 = 3;
ts = shSeries(1e-9*randn(n1,n1,T), Ss = zeros(n1,n1,T), ...
    Epochs = 2002 + (0:T-1)'/12);
clim = ts.climatology();
verifyError(testCase, @() clim.periodic(1), 'shClimatology:periodic:badIndex');
end

function testAddDegree1NoEpochID(testCase)
g = shCoefficients(zeros(3), zeros(3));
tn = struct('epochs', 2008.29, 'C10', 1e-10, 'C11', 2e-10, 'S11', 3e-10, ...
    'sigmaC10', 1e-12, 'sigmaC11', 1e-12, 'sigmaS11', 1e-12);
verifyError(testCase, @() g.addDegree1(tn), 'shCoefficients:addDegree1:noEpoch');
end

% =============================================================== v2.4
function testTriangleDiffModeFullSineWing(testCase)
% Regression (v2.4.2): the RefC/RefS difference branch masked S with
% tril(...,-1), blanking the sine SECTORALS S_nn and rendering the left
% wing one column narrower than the C wing in every diff triangle
% (demo D04/D07 figures). Pin the rendered CData: every valid sine cell
% (n >= m >= 1, sectorals included) must be finite; m=0 must be NaN on
% the sine side; the C wing must span m = 0..n.
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
L = 8; n1 = L + 1;
C = tril(ones(n1));                              % all valid cells nonzero
S = tril(ones(n1)); S(:, 1) = 0;                 % incl. sectorals S_nn
ax = axes('Parent', fig);
shLowLevel.plotSHCoeffTriangle(C, S, 'RefC', 0*C, 'RefS', 0*S, 'Ax', ax);
im = findobj(ax, 'Type', 'image');
verifyNotEmpty(testCase, im, 'no image object rendered');
img = im(1).CData;                               % (L+1) x (2L+1)
verifySize(testCase, img, [n1, 2*L + 1]);
for n = 0:L
    for m = 1:n                                  % sine wing at x = -m
        verifyTrue(testCase, isfinite(img(n+1, L+1-m)), sprintf( ...
            'sine cell S(%d,%d) missing from diff triangle', n, m));
    end
    for m = 0:n                                  % cosine wing at x = +m
        verifyTrue(testCase, isfinite(img(n+1, L+1+m)), sprintf( ...
            'cosine cell C(%d,%d) missing from diff triangle', n, m));
    end
    if n < L                                     % outside the triangle
        verifyTrue(testCase, all(isnan(img(n+1, [1:L-n, L+2+n:end]))), ...
            sprintf('degree %d shows cells beyond |m| = n', n));
    end
end
end


function testNoMapIsDrawnHere(testCase)
%TESTNOMAPISDRAWNHERE geoMap is the single cartographic authority
%   (v3.32.0). This replaces the contract test of shLowLevel.plotSHMap,
%   which is gone: there were two renderers in two toolboxes, in
%   different projections, and no instrument compared them.
%
%   What is asserted here is that the drawing entry points FAIL WELL
%   when geoMap is absent - which is the state of the CI machine, so
%   this is the path a user without geoMap actually meets. The drawing
%   itself is geoMap's territory and is tested there.
%
%   NOTE the early return below: on a machine WITH geoMap this test stops
%   after the first assertion, so everything past it runs only in CI.
%   That is how a bad shSeries constructor call in this very test passed
%   a 264-test acceptance run and failed CI - the two runs cover
%   different halves, and neither is redundant.
verifyEmpty(testCase, which('shLowLevel.plotSHMap'), ...
    'the second renderer must stay deleted');

if ~isempty(which('geo.map'))
    return      % geoMap present: the error path below cannot be reached
end
rng(9);
L = 5; n1 = L + 1;
C = tril(randn(n1)) * 1e-10;
g = shCoefficients(C, zeros(n1));
lat = -60:30:60; lon = 0:90:270;

verifyError(testCase, @() g.map(lat, lon, Quantity = "geoid"), ...
    'shLowLevel:requireGeoMap:geoMapRequired');
verifyError(testCase, @() shLowLevel.requireGeoMap(), ...
    'shLowLevel:requireGeoMap:geoMapRequired');

% the numbers are still available without geoMap - that is the point of
% the bridge, and the error message says so
b = g.toGrid(lat, lon, Quantity = "geoid");
verifyEqual(testCase, size(b.Z), [numel(lat), numel(lon)]);
verifyEqual(testCase, b.Units, "m");

% and the animation refuses BEFORE synthesizing, not after
ts = shSeries(repmat(C, 1, 1, 2), Ss = zeros(n1, n1, 2), ...
    Epochs = [2010.1; 2010.2]);   % raw-stack form needs a matching Ss
verifyError(testCase, @() shLowLevel.writeAnimation(ts, ...
    fullfile(tempdir, 'never_written.avi'), Quantity = "geoid"), ...
    'shLowLevel:requireGeoMap:geoMapRequired');
verifyFalse(testCase, isfile(fullfile(tempdir, 'never_written.avi')));
end

function testSpectrumOverlays(testCase)
rng(82);
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
L = 30; n1 = L + 1;
C = tril(randn(n1)) * 1e-9 ./ max(1, (0:L)').^2;
S = tril(randn(n1), -1) * 1e-9 ./ max(1, (0:L)').^2; S(:, 1) = 0;
sC = 1e-11 * max(1, (0:L)') / 10 .* ones(n1) .* tril(ones(n1));
spec = shLowLevel.shDegreeRMS(C, S, 'R', 6378136.3, ...
    'SigmaC', sC, 'SigmaS', sC);
ax = axes('Parent', fig);
h = shLowLevel.plotSHSpectrum(spec, 'Ax', ax, 'Kaula', 1e-5, 'MarkCrossover', true);
verifyClass(testCase, h(1), 'matlab.graphics.chart.primitive.Line');
end

function testWriteAnimationSmoke(testCase)
rng(83);
L = 8; n1 = L + 1; T = 2;
Cs = randn(n1, n1, T) * 1e-9; Ss = randn(n1, n1, T) * 1e-9;
for t = 1:T
    Cs(:, :, t) = tril(Cs(:, :, t));
    Ss(:, :, t) = tril(Ss(:, :, t), -1); Ss(:, 1, t) = 0;
end
ts = shSeries(Cs, Ss = Ss, Epochs = [2010.1 2010.2]);
tmp = [tempname '.avi'];                                          % CI-portable
cleanup = onCleanup(@() deleteIfThere(tmp)); %#ok<NASGU>
% v3.32.0: geoMap draws the frames and is not on this machine, so what
% is exercised here is the CONTAINER - codec choice, extension
% validation, frame rate and the sidecar, which are the parts that have
% bitten before and which never needed a renderer.
frames = uint8(randi([0 255], 60, 120, 3, 3));
shLowLevel.writeFrames(frames, tmp, FrameRate = 2, ...
    SidecarExtra = struct('quantity', 'geoid'));
verifyTrue(testCase, isfile(tmp));
d = dir(tmp);
verifyGreaterThan(testCase, d.bytes, 1000);
verifyTrue(testCase, isfile([tmp '.provenance.json']));   % v2.7.0
txt = fileread([tmp '.provenance.json']);
verifyTrue(testCase, contains(txt, '"nFrames"'));
verifyTrue(testCase, contains(txt, '"quantity"'));
delete([tmp '.provenance.json']);

% the named errors, not a codec complaint
verifyError(testCase, @() shLowLevel.writeFrames(frames, ...
    fullfile(tempdir, 'x.gif')), 'shLowLevel:writeFrames:badExtension');
verifyError(testCase, @() shLowLevel.writeFrames(uint8(zeros(4, 4, 3)), ...
    tmp), 'shLowLevel:writeFrames:badSize');
end

function deleteIfThere(f)
if isfile(f), delete(f); end
end

function testBasinScalingRecoversFactor(testCase)
rng(84);
% operator: pure Gaussian attenuation as a tvANS-like op via matFilter
L = 20; idx = shLowLevel.shIndex(L, Nmin = 0);
Wn = shLowLevel.shGaussianWeights(L, 500);
W = diag(Wn(idx.n + 1));
T = 10; ep = 2010 + (0:T-1)/12;
% static matrix operator (Gaussian in idx ordering)
% model series: fixed pattern, varying amplitude
n1 = L + 1;
pat = tril(randn(n1)) * 1e-9; patS = tril(randn(n1), -1) * 1e-9;
patS(:, 1) = 0;
amp = 1 + 0.5 * sin(2*pi*(1:T)/T);
Cs = zeros(n1, n1, T); Ss = Cs;
for t = 1:T
    Cs(:, :, t) = amp(t) * pat; Ss(:, :, t) = amp(t) * patS;
end
tsM = shSeries(Cs, Ss = Ss, Epochs = ep);
b = shLowLevel.basinKernel(idx, [ -10 100; -10 140; 25 140; 25 100 ]);
[k, info] = shLowLevel.basinScaling(W, b, tsM, Idx = idx, TYears = ep);
% k must invert the operator's basin-average attenuation: with a FIXED
% pattern, aTrue = k * aFilt exactly, so sigmaK ~ 0
x1 = shLowLevel.vecFromCS(pat, patS, idx);
kExact = (b' * x1) / (b' * (W * x1));
verifyEqual(testCase, k, kExact, 'RelTol', 1e-10);
verifyLessThan(testCase, info.sigmaK, 1e-8 * abs(k));
verifyEqual(testCase, info.nMatched, T);
verifyError(testCase, ...
    @() shLowLevel.basinScaling(W, b(1:3), tsM, Idx = idx, TYears = ep), ...
    'shLowLevel:basinScaling:badKernel');
end

function testDemoRegistryAndSmoke(testCase)
reg = demo_shAnalysis("list");
verifyEqual(testCase, numel(reg), 16);
verifyEqual(testCase, numel(unique([reg.id])), 16);
verifyTrue(testCase, all(arrayfun(@(r) isa(r.run, 'function_handle'), reg)));
% two cheap cases run headless without touching the screen; a failing
% demo raises demo:casesFailed, which is a hard test failure here
% (D01 failing via an unqualified compat-era plot call slipped through
% this smoke test once - never again)
verifyWarningFree(testCase, ...
    @() demo_shAnalysis(["D01", "D13"], Visible = false));
close all hidden;
verifyError(testCase, @() demo_shAnalysis("D99"), 'shAnalysis:demo:unknownCase');
% fail-and-continue contract: D16 into an impossible target (a FILE
% posing as OutDir) must not abort the run (warning instead);
% StopOnError=true must rethrow. writeGrid itself creates missing
% folders since v2.4.1, so a plain nonexistent dir no longer fails.
badDir = [tempname, '.txt'];
fid = fopen(badDir, 'w'); fclose(fid);
cleanupBad = onCleanup(@() delete(badDir)); %#ok<NASGU>
fprintf(['\n  NOTE: the following D16 "FAILED" line is INTENTIONAL - ' ...
    'it exercises the fail-and-continue contract.\n']);
verifyWarning(testCase, ...
    @() demo_shAnalysis("D16", Visible = false, OutDir = badDir), ...
    'shAnalysis:demo:casesFailed');
close all hidden;
verifyError(testCase, ...
    @() demo_shAnalysis("D16", Visible = false, OutDir = badDir, ...
    StopOnError = true), ?MException);
end

function testAPIExamplesRun(testCase)
% v2.5: every runnable example of the API reference (docs/
% apiExamples.json - the SAME file the workflow-guide Part IV is built
% from) must execute against the canonical fixture workspace. This is
% the executable link between documentation and contract: an API change
% that breaks a documented example fails runTest_shAnalysis.
root = fileparts(fileparts(mfilename('fullpath')));
J = jsondecode(fileread(fullfile(root, 'docs', 'apiExamples.json')));
d = testCase.TestData.dataDir;
tmp = tempname; mkdir(tmp);
old = cd(tmp);
cleanup = onCleanup(@() cd(old));
cleanup2 = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
% bare-filename fixtures into the cwd
for f = ["ITSG-Grace2018_n60_2008-04.gfc", ...
         "ITSG-Grace_operational_n60_2025-12.gfc", ...
         "TN-13_GEOC_CSR_RL06.3.txt", "TN-14_C30_C20_SLR_GSFC.txt", ...
         "test_variable.gfct", ...
         "ITSG-Grace2018_n96_2008-04_head12.snx"]
    copyfile(fullfile(d, f), tmp);
end
% a temporary, empty pool: no example may read the user's pool through a
% helper (A8 has none). v13.0.0: no function looks a pool up, so an
% example names its files by absolute path, below dataDir
[~, poolBack] = shxTempDataPool(); %#ok<ASGLU>
ws = buildAPIWorkspace(tmp);
set(groot, 'defaultFigureVisible', 'off');
cleanup3 = onCleanup(@() set(groot, 'defaultFigureVisible', 'on')); %#ok<NASGU>
failures = strings(1, 0);
for k = 1:numel(J)
    if ~J(k).run, continue; end
    try
        runAPISnippet(J(k).example, ws);
    catch err
        failures(end+1) = J(k).name + ": " + err.message; %#ok<AGROW>
    end
    close all
end
verifyEmpty(testCase, failures, "API examples failed:" + newline + ...
    strjoin(failures, newline));
end

function ws = buildAPIWorkspace(tmp)
% canonical fixture workspace for the API examples (real data chain)
ws = struct();
ws.dataDir = string(tmp);            % the examples' files, by absolute path
ws.g = shCoefficients.read(fullfile(tmp, "ITSG-Grace2018_n60_2008-04.gfc"), ...
    Epoch = 2008 + 3.5/12);
ws.gF = ws.g.gaussian(350);
ws.g10 = ws.g.truncate(10);
ws.idx = shLowLevel.shIndex(10);
ws.x = shLowLevel.vecFromCS(ws.g10.C, ws.g10.S, ws.idx);
ws.GM = ws.g.GM; ws.R = ws.g.R;
ws.GMref = 3.986004415e14; ws.Rref = 6.3781363e6;
nn = (0:120)';
ws.kn = -0.3 * nn ./ (nn + 6);
% Love-number table via the reader (real-life G7 path)
lnRows = compose("%d %.6f %.6f %.6f", nn, -0.9 * nn ./ (nn + 4), ...
    0.1 * nn ./ (nn + 8), -0.3 * nn ./ (nn + 6));
writelines(["# n h l k"; lnRows], "ln_table.txt");
ws.LN = shLowLevel.readLoveNumbers(fullfile(tmp, "ln_table.txt"), Nmax = 120);
copyfile("ln_table.txt", "prem_load.txt");   % readLoveNumbers help example
ws.lat = -88:8:88; ws.lon = 0:12:348;    % = the grid axes below
ws.latPts = [10 20 30]; ws.lonPts = [40 50 60];
ws.latGc = [10 20 30]; ws.latGd = [10.06 20.10 30.12];
ws.theta = deg2rad(30:15:60);
ws.grid = ws.g10.synthesis(-88:8:88, 0:12:348);
ws.tn13 = shLowLevel.readTN13(fullfile(tmp, "TN-13_GEOC_CSR_RL06.3.txt"));
ws.tn14 = shLowLevel.readTN14(fullfile(tmp, "TN-14_C30_C20_SLR_GSFC.txt"));
ws.model = shLowLevel.shReadGFC(fullfile(tmp, "test_variable.gfct"));   % struct incl. variableTerms
% synthetic monthly series + tvANS chain
rng(31);
L = 10; T = 48; n1 = L + 1;              % same L as ws.idx = shIndex(10)
tY = 2019 + (0:T-1)'/12;                 % continuous TN-13/14 coverage
mL = tril(true(n1)); mL1 = mL; mL1(:, 1) = false;
Cs = zeros(n1, n1, T); Ss = Cs;
for t = 1:T
    Cs(:,:,t) = (mL .* randn(n1)) * 1e-9 + (mL * 2e-9) * cos(2*pi*tY(t));
    Ss(:,:,t) = (mL1 .* randn(n1)) * 1e-9;
end
ws.ts = shSeries(Cs, Ss = Ss, Epochs = tY);
ws.Cs = Cs; ws.Ss = Ss;                  % shSeries constructor example
ws.C = ws.g10.C; ws.S = ws.g10.S;        % shCoefficients constructor example
ws.gad = ws.g;                           % plus: epoch-matched background
ws.gMean = ws.g;                         % minus: any compatible field
ws.w = ones(size(ws.g.C));               % times: per-coefficient weights
ws.c20slr = ws.tn14.C20(1);              % setCoefficient
ws.tsGAD = ws.ts;                        % restore: epoch-matched series
[ws.clim, ws.resid] = ws.ts.climatology(Periods = 161/365.25);
idxF = shLowLevel.shIndex(L);
ws.Ac = exp(-idxF.n / 3) .* randn(idxF.P, 1);
[ws.tsF, ws.op, ws.info] = ws.ts.filter("tvANS", Blocks = "off");
ws.B = randn(idxF.P, 2);
ws.b = ws.B(:, 1);
[ws.avg, ws.out] = shLowLevel.basinDeconvolve(ws.B, ws.op);
ws.Y3 = [ws.avg(1, :)', ws.avg(1, :)' + 2e-4 * randn(T, 1), ...
    ws.avg(1, :)' + 5e-4 * randn(T, 1)];   % 3-center stack for TCH
ws.tYears = tY;
XV = zeros(ws.idx.P, T);                 % idx-ordered raw stack (L = 10)
for t = 1:T
    XV(:, t) = shLowLevel.vecFromCS(Cs(:,:,t), Ss(:,:,t), ws.idx);
end
ws.X = XV;
[~, ws.Xres] = shLowLevel.fitDeterministicModel(XV, tY);   % idx-ordered residuals
ws.N = shLowLevel.buildNoiseCov(ws.Xres, ws.idx);
A0 = randn(ws.idx.P);
ws.M = (A0 * A0' / ws.idx.P) * 1e-20;   % SPD "covariance" for errorMap
% three 'centers' for combineCenters: identical series suffice for
% an example run (shSeries has no plus by design - restore covers it)
ws.tsCSR = ws.ts; ws.tsGFZ = ws.ts; ws.tsJPL = ws.ts;
ws.giaModel = 1e-10 * ws.g10;
ws.gLoad = ws.g10; ws.oceanMask = [];   % fingerprint example not run
ws.res = randn(200, 1);
ws.coef = []; ws.t0 = 2016.0;           % fromCoef example not run
ws.gT10 = ws.g10;
end

function runAPISnippet(code, ws)
% evaluate one documented example inside the fixture workspace
fn = fieldnames(ws);
for kk = 1:numel(fn)
    eval(sprintf('%s = ws.%s;', fn{kk}, fn{kk}));  %#ok<EVLDOT>
end
eval(code);  %#ok<EVLC>
end

function testSetupDryRunPlan(testCase)
% setup_shAnalysis(DryRun=true) must have ZERO side effects and return
% its plan and the data catalogue. v8.0.0: nothing is downloaded, and
% every download or fixture option of v7.0.0 is refused by name.
p0 = path;
restore = onCleanup(@() path(p0)); %#ok<NASGU>
[~, poolBack] = shxTempDataPool(); %#ok<ASGLU>   % set, and not read: v13.0.0
s = setup_shAnalysis(DryRun = true, Save = true, Docs = true, Quiet = true);
verifyEqual(testCase, [s.dataPool, s.dataFolder], ["", ""], ...
    'the setup looks no pool up: DATAPOOL is set here and must not be read');
verifyEmpty(testCase, s.locations);
verifyTrue(testCase, isscalar(s.optional) && startsWith(s.optional, "optional: geoMap "));
verifyEqual(testCase, path, p0);                 % path untouched
verifyEqual(testCase, s.pathAction, "planned");
txt = strjoin(s.plan, newline);
verifyTrue(testCase, contains(txt, "savepath"));
verifyTrue(testCase, contains(txt, "builddocsearchdb"));
verifyTrue(testCase, contains(txt, "nothing is downloaded"));
verifyFalse(testCase, contains(txt, "fetch"));
verifyFalse(testCase, isfield(s, 'fetched') || isfield(s, 'sizeMB'));
cat = shLowLevel.dataCatalogue(DataPool = s.dataPool);
verifyEqual(testCase, [s.catalogue.id], [cat.id]);
verifyTrue(testCase, startsWith(s.data(1), "Data ("));
% everything off: the path line, the dependency line and the data line
s5 = setup_shAnalysis(DryRun = true, Quiet = true, Save = false, ...
    Docs = false);
verifyEqual(testCase, numel(s5.plan), 3);
verifyTrue(testCase, startsWith(s5.plan(1), "path:") && ...
    ~contains(s5.plan(1), "savepath"));
% the options of the downloads and the fixtures (v8.0.0) and the
% one-release options of v7.0.0 (v9.0.0: DataFolder, MovePool and
% Permanent, the pre-7.0.0 name of Save) are gone, each refused by
% name - also in a dry run, also with a value that meant "off"
gone = {'Download', "none"; 'DDK', 3; 'Providers', "GFZ"; ...
    'Months', "2008-04"; 'Nmax', 96; 'Update', false; 'Proxy', "x"; ...
    'Fixtures', false; 'FixtureFetcher', @disp; 'FixtureList', "x.json"; ...
    'TestDataFolder', tempdir; 'DataFolder', tempdir; 'MovePool', false; ...
    'Permanent', false; ...
    ... % v13.0.0: the setup stores no data location
    'SeriesFolder', tempdir; 'MasconFile', "x.nc"; 'GravisFolder', tempdir; ...
    'DDKFolder', tempdir};
for k = 1:size(gone, 1)
    verifyError(testCase, @() setup_shAnalysis('DryRun', true, 'Quiet', true, ...
        gone{k, 1}, gone{k, 2}), 'shAnalysis:setup:optionRemoved', gone{k, 1});
end
end

function testComparePlotsSmoke(testCase)
% v2.6.0 visualization smoke: taylorDiagram and the 4-panel figures of
% both compare aggregators build and close without error
old = get(0, 'DefaultFigureVisible');
cl = onCleanup(@() set(0, 'DefaultFigureVisible', old)); %#ok<NASGU>
set(0, 'DefaultFigureVisible', 'off');
figure;
h = shLowLevel.taylorDiagram(1.0, [0.8, 1.1], [0.9, 0.95], ...
    Labels = ["a", "b"], Normalize = true);
verifyTrue(testCase, isgraphics(h));
d = shxTestDataDir();
fG = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
verifyTrue(testCase, isfile(fG));
g = shCoefficients.read(fG, Epoch = 2008.29);
[~, h1] = shLowLevel.compareSolutions(g, g.gaussian(500), Plot = true, ...
    LatDeg = -85:5:85, LonDeg = 0:9:351);
verifyTrue(testCase, isgraphics(h1));
rng(11); n1 = 7; T = 24;
Cs = 1e-9 * randn(n1, n1, T); Ss = 1e-9 * randn(n1, n1, T);
mk = @(s) shSeries(Cs + s * 1e-11 * randn(n1, n1, T), ...
    Ss = Ss + s * 1e-11 * randn(n1, n1, T), Epochs = 2019 + (0:T-1)'/12);
[~, h2] = shLowLevel.compareSeries({mk(1), mk(2), mk(3)}, Plot = true, ...
    LatDeg = -80:20:80, LonDeg = 0:30:330);
verifyTrue(testCase, isgraphics(h2));
close all
end

function testProvenanceSidecars(testCase)
% v2.7.0: writers emit <file>.provenance.json (Sidecar=false disables)
% and writeGrid netCDF is CF-1.8 complete with a dynamic source stamp
rng(22); L = 6;
C = 1e-9 * randn(L+1); S = 1e-9 * randn(L+1); S(:, 1) = 0;
tmp = tempname; mkdir(tmp);
cl = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
fg = fullfile(tmp, 'out.gfc');
shLowLevel.writeGFC(fg, C, S, 3.986004415e14, 6378136.3);
sj = [fg '.provenance.json'];
verifyTrue(testCase, isfile(sj));
p = jsondecode(fileread(sj));
verifyTrue(testCase, contains(p.tool, "shAnalysis"));
verifyEqual(testCase, p.nmax, L);
verifyTrue(testCase, isfield(p, 'matlab') && isfield(p, 'created'));
% opt-out
fg2 = fullfile(tmp, 'out2.gfc');
shLowLevel.writeGFC(fg2, C, S, 3.986004415e14, 6378136.3, Sidecar = false);
verifyFalse(testCase, isfile([fg2 '.provenance.json']));
% netCDF: CF-1.8 attributes + sidecar
lat = -80:20:80; lon = 0:30:330;
G = randn(numel(lat), numel(lon));
fn = fullfile(tmp, 'grid.nc');
shLowLevel.writeGrid(fn, G, lat, lon, Name = "ewh", Units = "m");
verifyEqual(testCase, ncreadatt(fn, '/', 'Conventions'), 'CF-1.8');
verifyEqual(testCase, ncreadatt(fn, 'lat', 'standard_name'), 'latitude');
verifyEqual(testCase, ncreadatt(fn, 'lon', 'axis'), 'X');
verifyEqual(testCase, ncreadatt(fn, 'ewh', 'coordinates'), 'lat lon');
src = ncreadatt(fn, '/', 'source');
v = shLowLevel.version();
verifyTrue(testCase, contains(src, char(v.Version)));   % no stale stamps
verifyTrue(testCase, isfile([fn '.provenance.json']));
end

function testStandardChain(testCase)
% v3.1.0: the canonical pipeline entry point on fixtures - order,
% report, GIA subtraction, all three filter forms, error contracts
d = shxTestDataDir();
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
tn14 = fullfile(d, 'TN-14_C30_C20_SLR_GSFC.txt');
% the shipped GFZ fixture spells the release with an UNDERSCORE
% (RL06_3), unlike CSR and JPL. A dot here made assumeTrue filter this
% whole test out silently for four releases - a skipped test looks
% exactly like a green one in the summary, so verify the fixtures exist
% rather than assuming them away.
tn13 = fullfile(d, 'TN-13_GEOC_GFZ_RL06_3.txt');
verifyTrue(testCase, isfile(src), 'missing fixture: ' + string(src));
verifyTrue(testCase, isfile(tn14), 'missing fixture: ' + string(tn14));
verifyTrue(testCase, isfile(tn13), 'missing fixture: ' + string(tn13));
fol = tempname; mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
copyfile(src, fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'));
copyfile(src, fullfile(fol, 'ITSG-Grace2018_n60_2008-05.gfc'));
[ts, rep] = shLowLevel.standardChain(fol, TN14File = tn14, ...
    Degree1File = tn13, Filter = "gauss300", Quiet = true);
verifyEqual(testCase, ts.nEpochs, 2);
verifyEqual(testCase, numel(rep.steps), 4);      % read/TN14/deg1/filter
verifyEqual(testCase, rep.version.Name, "shAnalysis");   % D-002: a struct
verifyTrue(testCase, any(contains(string(ts.history), "gaussian", ...
    'IgnoreCase', true)) || numel(ts.history) >= 3);
% GIA: with t0 = first epoch, only the second epoch shifts
gT = shCoefficients(zeros(61), zeros(61));
gT = gT.setCoefficient(2, 0, 1e-9, NaN);
[t2, ~] = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    GIA = gT, GIAEpoch = NaN, Filter = "none", Quiet = true);
[t0, ~] = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = "none", Quiet = true);
dt = t2.epochs(2) - t2.epochs(1);
g2 = t2.at(2); g0 = t0.at(2);
% t0 = mean epoch. RelTol 1e-10 was never exercised (this whole test was
% filtered out by a fixture-name typo until v3.8.2) and is too tight for
% a value that survives a gfc write/read round trip: the epoch is stored
% as a decimal year in text, so dt carries the format's precision, not
% MATLAB's. Observed agreement 5.3e-10; 1e-8 still catches any real
% error in the GIA scaling, which would be a relative change of order 1.
verifyEqual(testCase, g0.C(3, 1) - g2.C(3, 1), (dt / 2) * 1e-9, ...
    'RelTol', 1e-8);
% custom W path (designFilter output drops in)
g1 = t0.at(1);
sc = 3e-11 * ones(61);
W = shLowLevel.designFilter(sc, sc, KaulaRMS = 1e-6);
[tw, repW] = shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1 = "none", Filter = W, Quiet = true);
verifyEqual(testCase, tw.nEpochs, 2);
verifyTrue(testCase, any(contains(repW.steps, "custom W")));
verifyError(testCase, @() shLowLevel.standardChain(fol, ...
    Filter = "bogus", TN14 = false, Degree1 = "none", Quiet = true), ...
    'shLowLevel:standardChain:badFilter');
verifyError(testCase, @() shLowLevel.standardChain(fol, ...
    TN14File = "no/such/file.txt", Degree1 = "none", Quiet = true), ...
    'shLowLevel:standardChain:noTN14');
end

function testVersionMetadata(testCase)
% shLowLevel.version reports toolbox metadata parsed from Contents.m - the
% single source of truth also honoured by MATLAB's ver().
v = shLowLevel.version();
verifyEqual(testCase, v.Name, "shAnalysis");
verifyTrue(testCase, ~isempty(regexp(v.Version, '^\d+\.\d+', 'once')));
verifyTrue(testCase, isfolder(v.Root));
txt = fileread(fullfile(v.Root, 'Contents.m'));
tok = regexp(txt, '^%\s*Version\s+(\S+).*?(\d{2}-\w{3}-\d{4})\s*$', ...
    'tokens', 'once', 'lineanchors');
verifyFalse(testCase, isempty(tok));
verifyEqual(testCase, v.Version, string(tok{1}));
verifyEqual(testCase, v.Date, string(tok{2}));
verifyTrue(testCase, contains(v.Provenance, "Claude"));
end

function testSpectrumPlotOptionsAndAxes(testCase)
rng(102);
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
L = 15; n1 = L + 1;
C = tril(randn(n1)) * 1e-9; S = tril(randn(n1), -1) * 1e-9; S(:, 1) = 0;
sd = shLowLevel.shDegreeRMS(C, S, 'SigmaC', abs(C)*0.1, 'SigmaS', abs(S)*0.1);
so = shLowLevel.shOrderRMS(C, S);
ax = axes('Parent', fig);
% linear x-axis contract (v2.4.1)
shLowLevel.plotSHSpectrum(sd, 'Ax', ax);
verifyEqual(testCase, ax.XScale, 'linear');
verifyEqual(testCase, ax.YScale, 'log');
% every quantity renders, degree and order domain
for q = ["amplitude", "rms", "variance", "cumamplitude", "cumrms", "cumvariance"]
    cla(ax); shLowLevel.plotSHSpectrum(sd, 'Ax', ax, 'Quantity', char(q));
    cla(ax); shLowLevel.plotSHSpectrum(so, 'Ax', ax, 'Quantity', char(q));
end
% contracts
verifyError(testCase, ...
    @() shLowLevel.plotSHSpectrum({sd, so}, 'Ax', axes('Parent', fig)), ...
    'shLowLevel:plotSHSpectrum:mixedDomains');
verifyError(testCase, ...
    @() shLowLevel.plotSHSpectrum(sd, 'Ax', axes('Parent', fig), ...
    'Quantity', 'variance', 'Kaula', 1e-5), ...
    'shLowLevel:plotSHSpectrum:kaulaDomain');
verifyError(testCase, ...
    @() shLowLevel.plotSHSpectrum(sd, 'Ax', axes('Parent', fig), 'Quantity', 'xxx'), ...
    'shLowLevel:plotSHSpectrum:badQuantity');
% triangle: no center line anymore (v2.4.1)
ax2 = axes('Parent', fig);
shLowLevel.plotSHCoeffTriangle(C, S, 'Ax', ax2);
verifyEmpty(testCase, findobj(ax2, 'Type', 'constantline'));
end

function testDataFolderAndDDKNames(testCase)
% v13.0.0: the helper names <pool>/GravityField and creates nothing; a
% DDK name is read from the DDKFolder the caller gives and is never
% looked up - DATAPOOL is set here and readDDK("DDK3") still refuses
[tmp, poolBack] = shxTempDataPool(); %#ok<ASGLU>
f = shLowLevel.dataFolder();
verifyEqual(testCase, char(f), char(string(tmp)));
verifyFalse(testCase, isfolder(f), 'the helper creates nothing');
% DDK mapping: 8 unique released names, DDK3 matches the excerpt's name
nm = shLowLevel.ddkNames();
verifyEqual(testCase, numel(nm), 8);
verifyEqual(testCase, numel(unique(nm)), 8);
verifyEqual(testCase, nm(3), "Wbd_2-120.a_1d12p_4");
% name resolution: the caller's folder only. The committed excerpt is cut
% to degree 30 and must NEVER answer a name
dd = fullfile(tmp, 'DDK'); mkdir(dd);
verifyEqual(testCase, shLowLevel.dataLocation("DDKFolder"), string(dd));
verifyError(testCase, @() shLowLevel.readDDK("DDK3"), ...
    'shLowLevel:readDDK:noDDKFolder');
verifyError(testCase, @() shLowLevel.readDDK("DDK3", DDKFolder = dd), ...
    'shLowLevel:readDDK:notInPool');
verifyError(testCase, @() shLowLevel.readDDK("DDK3", DDKFolder = "DDK"), ...
    'shLowLevel:readDDK:pathNotAbsolute');
copyfile(fullfile(shxTestDataDir(), char(nm(3))), dd);
W = shLowLevel.readDDK("DDK3", Nmax = 20, DDKFolder = dd);
verifyEqual(testCase, W.nmax, 20);
verifyEqual(testCase, W.name, string(fullfile(dd, char(nm(3)))));
verifyError(testCase, @() shLowLevel.readDDK("DDK7", DDKFolder = dd), ...
    'shLowLevel:readDDK:notInPool');
% a bare file name is found on the MATLAB path (here the current
% folder); a name with a folder part is refused
old = cd(dd); back = onCleanup(@() cd(old));
verifyEqual(testCase, shLowLevel.readDDK(nm(3), Nmax = 20).blocks, W.blocks);
verifyError(testCase, @() shLowLevel.readDDK("./" + nm(3)), ...
    'shLowLevel:readDDK:pathNotAbsolute');
clear back
% the class routes take the W struct, or refuse a bare name the same way
g = shCoefficients(zeros(21), zeros(21));
verifyError(testCase, @() g.applyDDK("DDK3"), 'shLowLevel:readDDK:noDDKFolder');
verifyEqual(testCase, g.applyDDK(W).nmax, 20);
end

function testDataFolderResolvesThePool(testCase)
%TESTDATAFOLDERRESOLVESTHEPOOL v13.0.0 (docs/DATA_POOL.md section 1): the
%   helpers take the pool from the DataPool argument, else from DATAPOOL,
%   else refuse; the data folder is <pool>/GravityField. Nothing else is
%   read - READING_DATA_POOL and the preferences shAnalysis/dataFolder
%   (both until 9.0.0) and astrobayer/dataPool (until 13.0.0), all set
%   here, change nothing - nothing is created, and a relative pool is
%   refused. setup_shAnalysis inspects a DataPool it is given and stores
%   nothing: no preference, no variable, no folder. The variables, the
%   preferences and the path are restored afterwards.
[~, poolBack] = shxTempDataPool(); %#ok<ASGLU>
p0 = path; pathBack = onCleanup(@() path(p0)); %#ok<NASGU>
oldBack = keepOldNames(); %#ok<NASGU>
setenv('DATAPOOL', '');
p = string({tempname, tempname, tempname, tempname, tempname});
cl = onCleanup(@() arrayfun(@rmIfFolder, p)); %#ok<NASGU>
gf = p + filesep + "GravityField";
% the names of older versions set, nothing else: no pool, no warning
setenv('READING_DATA_POOL', p(2));
setpref('shAnalysis', 'dataFolder', char(p(3)));
setpref('astrobayer', 'dataPool', char(p(4)));
verifyError(testCase, @() shLowLevel.dataFolder(), 'shLowLevel:dataFolder:noDataPool');
verifyError(testCase, @() shLowLevel.dataPool(), 'shLowLevel:dataPool:noDataPool');
f = verifyWarningFree(testCase, @() shLowLevel.dataFolder(Probe = true));
verifyEqual(testCase, f, "");
[q, src] = verifyWarningFree(testCase, @() shLowLevel.dataPool(Probe = true));
verifyEqual(testCase, [q, src], ["", ""]);
% DATAPOOL: named, not made
setenv('DATAPOOL', p(1));
f = shLowLevel.dataFolder();
verifyEqual(testCase, f, gf(1));
verifyFalse(testCase, isfolder(f) || isfolder(p(1)), 'a helper creates nothing');
[q, src] = shLowLevel.dataPool();
verifyEqual(testCase, [q, src], [p(1), "environment"]);
% the DataPool argument before the variable
[q, src] = shLowLevel.dataPool(DataPool = p(5));
verifyEqual(testCase, [q, src], [p(5), "argument"]);
verifyEqual(testCase, shLowLevel.dataFolder(DataPool = p(5)), gf(5));
% a relative pool is refused, from either source, Probe or not
verifyError(testCase, @() shLowLevel.dataPool(DataPool = "pool"), ...
    'shLowLevel:dataPool:pathNotAbsolute');
setenv('DATAPOOL', 'relative/pool');
verifyError(testCase, @() shLowLevel.dataPool(Probe = true), ...
    'shLowLevel:dataPool:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.dataLocation("DDKFolder"), ...
    'shLowLevel:dataPool:pathNotAbsolute');
setenv('DATAPOOL', p(1));
% the setter of the old preference is gone: refused, nothing stored
verifyError(testCase, @() shLowLevel.dataFolder(p(5)), 'shLowLevel:dataFolder:removed');
verifyError(testCase, @() shLowLevel.dataFolder("reset"), 'shLowLevel:dataFolder:removed');
% a pool whose GravityField lies inside the toolbox: refused; Probe
% does not refuse
root = fileparts(fileparts(which('shLowLevel.dataFolder')));
setenv('DATAPOOL', root);
verifyError(testCase, @() shLowLevel.dataFolder(), ...
    'shLowLevel:dataFolder:insideToolbox');
verifyEqual(testCase, shLowLevel.dataFolder(Probe = true), "");
% setup with DATAPOOL set and no DataPool: the variable is not read;
% every product is listed, none inspected, and the setup does not fail
setenv('DATAPOOL', p(1));
off = {'Save', false, 'Docs', false, 'Quiet', true};
s = setup_shAnalysis(off{:});
verifyEqual(testCase, [s.dataPool, s.dataFolder], ["", ""]);
verifyTrue(testCase, contains(s.data(1), "no folder inspected"));
verifyFalse(testCase, any([s.catalogue.present]));
verifyEqual(testCase, nnz(startsWith(s.data, "  [product] ")), numel(s.catalogue));
% DataPool: relative, missing and inside the toolbox are refused, and a
% missing one is not made
verifyError(testCase, @() setup_shAnalysis(off{:}, DataPool = "pool"), ...
    'shAnalysis:setup:pathNotAbsolute');
verifyError(testCase, @() setup_shAnalysis(off{:}, DataPool = p(5)), ...
    'shAnalysis:setup:poolNotFolder');
verifyFalse(testCase, isfolder(p(5)));
verifyError(testCase, @() setup_shAnalysis(off{:}, ...
    DataPool = root), 'shAnalysis:setup:badDataPool');
% an existing pool is inspected, in a dry run and in a run, and NOTHING
% is kept of it: no preference written, no variable set, no folder made
mkdir(p(5));
for dry = [true, false]
    s = setup_shAnalysis(off{:}, DryRun = dry, DataPool = p(5));
    verifyEqual(testCase, [s.dataPool, s.dataFolder], [p(5), gf(5)]);
    verifyEqual(testCase, s.data(1), "Data (pool " + p(5) + ")");
    verifyEqual(testCase, s.locations, ["SeriesFolder", "MasconFile", ...
        "GravisFolder", "DDKFolder"] + " = (absent)");
end
verifyEqual(testCase, string(getpref('astrobayer', 'dataPool')), p(4));
verifyEqual(testCase, string(getpref('shAnalysis', 'dataFolder')), p(3));
verifyEqual(testCase, string(getenv('DATAPOOL')), p(1));
d = dir(p(5));
verifyEmpty(testCase, setdiff({d.name}, {'.', '..'}), 'the setup creates nothing');
for v = ["SHX_SERIES_FOLDER", "SHX_MASCON_FILE", "SHX_GRAVIS_FOLDER", "SHX_DDK_FOLDER"]
    verifyEmpty(testCase, getenv(v), v + " is set by nothing since v13.0.0");
end
% the catalogue on its own refuses the same two mistakes
verifyError(testCase, @() shLowLevel.dataCatalogue(DataPool = "pool"), ...
    'shLowLevel:dataCatalogue:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.dataCatalogue(DataPool = p(2)), ...
    'shLowLevel:dataCatalogue:poolNotFolder');
end

function c = keepOldNames()
% restores READING_DATA_POOL and the preferences shAnalysis/dataFolder and
% astrobayer/dataPool as found: nothing reads them (v9.0.0, v13.0.0), and
% the test sets all three to show it
e = getenv('READING_DATA_POOL');
names = {'shAnalysis', 'dataFolder'; 'astrobayer', 'dataPool'};
had = false(1, 2); v = cell(1, 2);
for k = 1:2
    had(k) = ispref(names{k, 1}, names{k, 2});
    if had(k), v{k} = getpref(names{k, 1}, names{k, 2}); end
end
c = onCleanup(@() restoreOldNames(e, names, had, v));
end

function restoreOldNames(e, names, had, v)
setenv('READING_DATA_POOL', e);
for k = 1:2
    if had(k)
        setpref(names{k, 1}, names{k, 2}, v{k});
    elseif ispref(names{k, 1}, names{k, 2})
        rmpref(names{k, 1}, names{k, 2});
    end
end
end

function testStandardChainReadsTheTNFolder(testCase)
%TESTSTANDARDCHAINREADSTHETNFOLDER v13.0.0: standardChain looks nothing
%   up. Until then its TN-13/TN-14 files defaulted to <dataFolder>/TN and
%   a DDK name to <dataFolder>/DDK; now each is the caller's absolute
%   path, and a missing one is refused BEFORE any file is read: TN14 true
%   with no TN14File (noTN14), a Degree1 with no Degree1File (noTN13), a
%   DDK name with no DDKFolder (noDDKFolder). A pool is set here, with
%   the TN files in its TN folder, to show that it is not read. The paths
%   given are the paths recorded.
d = shxTestDataDir();
tn14 = 'TN-14_C30_C20_SLR_GSFC.txt'; tn13 = 'TN-13_GEOC_CSR_RL06.3.txt';
verifyTrue(testCase, isfile(fullfile(d, tn14)), 'missing excerpt: ' + string(tn14));
verifyTrue(testCase, isfile(fullfile(d, tn13)), 'missing excerpt: ' + string(tn13));
[df, c2] = shxTempDataPool(); %#ok<ASGLU>
tnDir = string(fullfile(df, 'TN'));
mkdir(tnDir);
copyfile(fullfile(d, tn14), tnDir);
copyfile(fullfile(d, tn13), tnDir);
f14 = string(fullfile(tnDir, tn14)); f13 = string(fullfile(tnDir, tn13));
fol = tempname; mkdir(fol); c3 = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
copyfile(src, fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'));
copyfile(src, fullfile(fol, 'ITSG-Grace2018_n60_2008-05.gfc'));
verifyError(testCase, @() shLowLevel.standardChain(fol, Degree1 = "CSR", ...
    Filter = "none", Quiet = true), 'shLowLevel:standardChain:noTN14');
verifyError(testCase, @() shLowLevel.standardChain(fol, TN14File = f14, ...
    Degree1 = "CSR", Filter = "none", Quiet = true), ...
    'shLowLevel:standardChain:noTN13');
verifyError(testCase, @() shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1 = "none", Filter = "DDK3", Quiet = true), ...
    'shLowLevel:standardChain:noDDKFolder');
% a folder that is not a folder is still refused first where it is read
[ts, rep] = shLowLevel.standardChain(fol, TN14File = f14, Degree1 = "CSR", ...
    Degree1File = f13, Filter = "none", Quiet = true);
verifyEqual(testCase, ts.nEpochs, 2);
verifyTrue(testCase, any(rep.steps == "TN-14 C20/C30 (" + f14 + ")"), ...
    strjoin(rep.steps, " | "));
verifyTrue(testCase, any(rep.steps == "degree-1 CSR (" + f13 + ")"), ...
    strjoin(rep.steps, " | "));
% a DDK name with its folder: the released name is read from it
dd = tempname; mkdir(dd); c4 = onCleanup(@() rmIfFolder(dd)); %#ok<NASGU>
copyfile(fullfile(d, 'Wbd_2-120.a_1d12p_4'), dd);
[t3, rep3] = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = "DDK3", DDKFolder = dd, Truncate = 30, Quiet = true);
verifyEqual(testCase, t3.nmax, 30);
verifyTrue(testCase, any(rep3.steps == "filter: DDK3"), strjoin(rep3.steps, " | "));
W = shLowLevel.readDDK("DDK3", DDKFolder = dd);
t4 = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = W, Truncate = 30, Quiet = true);
verifyEqual(testCase, t3.Cs, t4.Cs);
end

function testDataLocationsDefaultBelowTheDataFolder(testCase)
%TESTDATALOCATIONSDEFAULTBELOWTHEDATAFOLDER v13.0.0: shLowLevel.dataLocation
%   names four places of the pool layout below <pool>/GravityField, the
%   pool being the DataPool argument, else DATAPOOL - and nothing else:
%   the SHX_ variables and the shAnalysis preferences of v6.6.0, set
%   here, are not read. A place counts only where it exists - absent is
%   "", never an error, and nothing is created. SeriesFolder is every
%   ITSG release folder that exists, ITSG-Grace2018 first; the flat
%   series/itsg/monthly of before v12.0.0 is not read; the mascon file is
%   the first .nc by name. The test excerpts are the committed folder,
%   whatever the pool says. setup_shAnalysis reports the four places of a
%   DataPool it is given.
names = ["SeriesFolder", "MasconFile", "GravisFolder", "DDKFolder"];
vars = ["SHX_SERIES_FOLDER", "SHX_MASCON_FILE", "SHX_GRAVIS_FOLDER", ...
        "SHX_DDK_FOLDER"];
[root, poolBack] = shxTempDataPool(); %#ok<ASGLU>
pool = string(fileparts(root));
p0 = path; pathBack = onCleanup(@() path(p0)); %#ok<NASGU>
% the retired sources, set to an existing folder: they must change nothing
alt = tempname; mkdir(alt); c2 = onCleanup(@() rmIfFolder(alt)); %#ok<NASGU>
locBack = keepLocations(names, vars); %#ok<NASGU>
for k = 1:numel(names)
    setenv(vars(k), alt);
    setpref('shAnalysis', char(names(k)), alt);
end
setenv('DATAPOOL', '');
% no pool at all: every location is absent, without an error
for k = 1:numel(names)
    [p, src] = shLowLevel.dataLocation(names(k));
    verifyEqual(testCase, [p, src], ["", ""], names(k));
end
% the test excerpts are the committed folder, whatever the pool says
excerpts = fullfile(fileparts(fileparts( ...
    which('shLowLevel.testDataDir'))), 'tests', 'data', 'excerpts');
verifyEqual(testCase, shLowLevel.testDataDir(), excerpts);
% a pool whose folders do not exist yet: still absent, none created
setenv('DATAPOOL', pool);
for k = 1:numel(names)
    verifyEqual(testCase, shLowLevel.dataLocation(names(k)), "", names(k));
end
verifyFalse(testCase, isfolder(root));
% each place, once it is there
sub = {fullfile('series', 'itsg', 'ITSG-Grace2018', 'monthly', 'monthly_n96'), ...
    'mascon', 'GravIS', 'DDK'};
mkdir(fullfile(root, 'series', 'itsg', 'monthly'));    % the old flat folder
verifyEqual(testCase, shLowLevel.dataLocation("SeriesFolder"), "", ...
    'the flat series/itsg/monthly is not read since v12.0.0');
for k = 1:numel(sub), mkdir(fullfile(root, sub{k})); end
% a mascon folder without a .nc holds no mascon file
verifyEqual(testCase, shLowLevel.dataLocation("MasconFile"), "");
fclose(fopen(fullfile(root, 'mascon', 'b_mascon.nc'), 'w'));
fclose(fopen(fullfile(root, 'mascon', 'a_mascon.nc'), 'w'));
want = string(fullfile(root, sub));
want(2) = string(fullfile(root, 'mascon', 'a_mascon.nc'));   % first by name
for k = 1:numel(names)
    [p, src] = shLowLevel.dataLocation(names(k));
    verifyEqual(testCase, [p, src], [want(k), "default"], names(k));
end
verifyEqual(testCase, shLowLevel.testDataDir(), excerpts);
% the argument answers without the variable, and before it
setenv('DATAPOOL', '');
verifyEqual(testCase, shLowLevel.dataLocation("DDKFolder", DataPool = pool), want(4));
setenv('DATAPOOL', alt);
verifyEqual(testCase, shLowLevel.dataLocation("DDKFolder"), "");
verifyEqual(testCase, shLowLevel.dataLocation("DDKFolder", DataPool = pool), want(4));
s = setup_shAnalysis(DryRun = true, Quiet = true, DataPool = pool);
verifyEqual(testCase, s.locations, names + " = " + want);
% both releases, in the order Grace2018, operational
op = string(fullfile(root, 'series', 'itsg', 'ITSG-Grace_operational', ...
    'monthly', 'monthly_n96'));
mkdir(op);
[p, src] = shLowLevel.dataLocation("SeriesFolder", DataPool = pool);
verifyEqual(testCase, p, [want(1), op]);
verifyEqual(testCase, src, "default");
s = setup_shAnalysis(DryRun = true, Quiet = true, DataPool = pool);
verifyEqual(testCase, s.locations(1), "SeriesFolder = " + want(1) + pathsep + op);
verifyError(testCase, @() shLowLevel.dataLocation("DDKFolder", MustExist = true), ...
    'shLowLevel:options:unknownName');                     % retired in v13.0.0
verifyError(testCase, @() shLowLevel.dataLocation("TestDataFolder"), ...
    'MATLAB:validators:mustBeMember');           % retired in v8.0.0
verifyError(testCase, @() shLowLevel.dataLocation("SeriesFolders"), ...
    'MATLAB:validators:mustBeMember');
end

function testSetupPrintsTheDataCatalogue(testCase)
%TESTSETUPPRINTSTHEDATACATALOGUE The setup's data instructions (v8.0.0,
%   v13.0.0): for every product where to get it, which files and the
%   folder it goes to, and that every file stays as downloaded. Without
%   a DataPool nothing is inspected - every product is "[product]" and
%   its folder is written <pool>/... - although DATAPOOL is set here.
%   With one, a product is "[ok]" once a file matching its pattern is in
%   its folder, else "[missing]"; a series once any series folder but
%   itsg and GAX holds a .gfc or, as downloaded, the series' .zip
%   (v9.3.0). Nothing is downloaded, created or moved.
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
pool = string(fileparts(df));
p0 = path; pathBack = onCleanup(@() path(p0)); %#ok<NASGU>
off = {'Save', false, 'Docs', false, 'Quiet', true};
[cat, L] = shLowLevel.dataCatalogue();
verifyEqual(testCase, numel(cat), 12);
verifyTrue(testCase, startsWith(L(1), "Data (no folder inspected"));
verifyTrue(testCase, contains(L(2), "as downloaded") && contains(L(3), "downloadData"));
verifyEqual(testCase, nnz(startsWith(L, "  [product] ")), 12);
verifyEqual(testCase, nnz(startsWith(L, "  [missing] ")), 0);
verifyEqual(testCase, nnz(startsWith(L, "            to    <pool>" + filesep + ...
    "GravityField" + filesep)), 12);
verifyEqual(testCase, numel(L), 3 + 4 * 12);
verifyFalse(testCase, any([cat.present]));
s = setup_shAnalysis(off{:});
verifyEqual(testCase, s.data, L);
% with a pool: missing until a matching file is there, then ok
s = setup_shAnalysis(off{:}, DataPool = pool);
verifyEqual(testCase, s.data(1), "Data (pool " + pool + ")");
verifyEqual(testCase, nnz(startsWith(s.data, "  [missing] ")), 12);
verifyFalse(testCase, any([s.catalogue.present]));
verifyFalse(testCase, isfolder(df), 'the setup creates no folder');
look = @() shLowLevel.dataCatalogue(DataPool = pool);
tn = fullfile(df, 'TN'); mkdir(tn);
writeText(fullfile(tn, 'README'), "not a TN file");
verifyFalse(testCase, cat2present(look(), "tn"));
writeText(fullfile(tn, 'TN-14_C30_C20_SLR_GSFC.txt'), "x");
% the flat folder of before v12.0.0 does not count; the server's does
mkdir(fullfile(df, 'series', 'itsg', 'monthly'));
writeText(fullfile(df, 'series', 'itsg', 'monthly', 'a.gfc'), "x");
verifyFalse(testCase, cat2present(look(), "itsgMonthly"));
m96 = fullfile(df, 'series', 'itsg', 'ITSG-Grace2018', 'monthly', 'monthly_n96');
mkdir(m96); writeText(fullfile(m96, 'a.gfc'), "x");
sx = fullfile(df, 'series', 'itsg', 'ITSG-Grace2018', 'monthly', 'normals_SINEX', 'monthly_n96');
mkdir(sx); writeText(fullfile(sx, 'a.snx.gz'), "x");
dk = fullfile(df, 'series', 'itsg', 'ITSG-Grace2018', 'daily_kalman', 'daily_n40', '2008');
mkdir(dk); writeText(fullfile(dk, 'b.gfc'), "x");
[cat, L] = look();
verifyTrue(testCase, cat2present(cat, "itsgSinex") && cat2present(cat, "itsgDaily"));
verifyFalse(testCase, cat2present(cat, "itsgBackground"), ...
    'a monthly_n96 or daily file is not a background model');
verifyTrue(testCase, cat2present(cat, "tn") && cat2present(cat, "itsgMonthly"));
verifyFalse(testCase, cat2present(cat, "icgemSeries"));   % itsg is not a series
verifyTrue(testCase, any(L == "  [ok]      " + cat([cat.id] == "tn").name + ...
    "   " + string(tn)));
mkdir(fullfile(df, 'series', 'COST-G_RL02'));
writeText(fullfile(df, 'series', 'COST-G_RL02', 'COST-G_RL02.zip'), "x");
verifyTrue(testCase, cat2present(look(), "icgemSeries"), ...
    'a series kept as its downloaded .zip is not present (v9.3.0)');
delete(fullfile(df, 'series', 'COST-G_RL02', 'COST-G_RL02.zip'));
verifyFalse(testCase, cat2present(look(), "icgemSeries"));
writeText(fullfile(df, 'series', 'COST-G_RL02', 'b.gfc'), "x");
verifyTrue(testCase, cat2present(look(), "icgemSeries"));
% no product row asks to unpack or rename anything (v9.3.0)
verifyEqual(testCase, unique([cat.unpack]), "");
% the old fixture folder of v6.6.0 is not read: its files stay where
% they are, and the catalogue does not count them
old = fullfile(df, 'test_data'); mkdir(old);
writeText(fullfile(old, 'user.snx'), "user");
s = setup_shAnalysis(off{:}, DataPool = pool);
verifyFalse(testCase, isfield(s, 'moved'));
verifyTrue(testCase, isfile(fullfile(old, 'user.snx')));
verifyFalse(testCase, isfolder(fullfile(df, 'series', 'itsg', 'sinex')));
end

function testDataCatalogueMatchesDataPoolMd(testCase)
%TESTDATACATALOGUEMATCHESDATAPOOLMD D3: setup prints the catalogue in
%   code (shLowLevel.dataCatalogue), docs/DATA_POOL.md section 6.1 holds
%   it as a table; the two must name the same products, in the same
%   order, with the same folder and the same source. Read from the
%   document, not restated here.
txt = string(fileread(fullfile(testCase.TestData.root, 'docs', 'DATA_POOL.md')));
sec = extractBetween(txt, "### 6.1", "### 6.2");
assertNotEmpty(testCase, sec, 'DATA_POOL.md has no section 6.1');
L = splitlines(sec(1));
L = L(startsWith(L, "| `GravityField/"));
assertNotEmpty(testCase, L, 'no product row in DATA_POOL.md 6.1');
folder = strings(numel(L), 1); from = folder;
for k = 1:numel(L)
    row = replace(L(k), "\|", char(1));              % escaped bars stay in a cell
    c = strtrim(split(extractBetween(row, 2, strlength(row) - 1), "|"));
    c = replace(c, char(1), "|");
    folder(k) = strip(erase(c(1), "`"), 'right', '/');
    from(k) = c(3);
end
cat = shLowLevel.dataCatalogue(DataPool = "");
verifyEqual(testCase, folder, [cat.folder]', 'folders: DATA_POOL.md 6.1 vs dataCatalogue');
verifyEqual(testCase, from, [cat.from]', 'sources: DATA_POOL.md 6.1 vs dataCatalogue');
end

function testFromFolderReadsSeveralFoldersFirstWins(testCase)
%TESTFROMFOLDERREADSSEVERALFOLDERSFIRSTWINS v12.0.0: one series from a list
%   of folders, as shLowLevel.dataLocation("SeriesFolder") returns the two
%   ITSG releases. shLowLevel.seriesFiles lists every folder; an epoch two
%   folders hold is taken from the FIRST of the list, so the order says
%   which release wins; one folder reads exactly as before; standardChain
%   takes the list as it is. Folder A holds the Grace2018 file as
%   2008-04 and 2008-05, folder B the operational file as 2008-05 and
%   2008-06: the two 2008-05 fields differ, so which one was taken shows.
td = shLowLevel.testDataDir();
g18 = fullfile(td, 'ITSG-Grace2018_n60_2008-04.gfc');
gop = fullfile(td, 'ITSG-Grace_operational_n60_2025-12.gfc');
a = string(tempname); b = string(tempname); e = string(tempname);
mkdir(a); mkdir(b); mkdir(e);
ca = onCleanup(@() rmIfFolder(a)); %#ok<NASGU>
cb = onCleanup(@() rmIfFolder(b)); %#ok<NASGU>
ce = onCleanup(@() rmIfFolder(e)); %#ok<NASGU>
copyfile(g18, fullfile(a, 'ITSG-Grace2018_n60_2008-04.gfc'));
copyfile(g18, fullfile(a, 'ITSG-Grace2018_n60_2008-05.gfc'));
copyfile(gop, fullfile(b, 'ITSG-Grace_operational_n60_2008-05.gfc'));
copyfile(gop, fullfile(b, 'ITSG-Grace_operational_n60_2008-06.gfc'));
C18 = shCoefficients.read(g18).C;
Cop = shCoefficients.read(gop).C;
assumeFalse(testCase, isequal(C18, Cop), 'the two fixtures must differ');
f = shLowLevel.seriesFiles([a, b]);
verifyNumElements(testCase, f, 4);
verifyEqual(testCase, regexprep(f, '^.*[\\/]', ''), sort(regexprep(f, '^.*[\\/]', '')));
ts = shSeries.fromFolder([a, b]);
verifyEqual(testCase, ts.nEpochs, 3);
verifyEqual(testCase, ts.epochs, 2008 + ([4; 5; 6] - 0.5) / 12, 'AbsTol', 1e-12);
verifyEqual(testCase, ts.Cs(:, :, 2), C18, 'the first folder wins 2008-05');
verifyEqual(testCase, ts.Cs(:, :, 3), Cop);
tr = shSeries.fromFolder([b, a]);
verifyEqual(testCase, tr.nEpochs, 3);
verifyEqual(testCase, tr.Cs(:, :, 2), Cop, 'reversed: the other folder wins');
% one folder: the path of before v12.0.0, bit for bit
t1 = shSeries.fromFolder(a);
t0 = shSeries.read(fullfile(a, '*.gfc*'));
verifyTrue(testCase, isequaln(t1.Cs, t0.Cs) && isequaln(t1.epochs, t0.epochs) ...
    && isequal(t1.names, t0.names));
% Truncate and Pattern apply in every folder (dir() wildcards: * and ?
% only); both folders match 2008-05, and the first wins it
tt = shSeries.fromFolder([a, b], Pattern = "*_2008-05.gfc", Truncate = 10);
verifyEqual(testCase, [tt.nEpochs, tt.nmax], [1, 10]);
verifyEqual(testCase, tt.Cs(:, :, 1), C18(1:11, 1:11));
% the chain takes the list
[tc3, rep] = shLowLevel.standardChain([a, b], TN14 = false, Degree1 = "none", ...
    Filter = "none", Quiet = true);
verifyEqual(testCase, tc3.nEpochs, 3);
verifyNumElements(testCase, rep.files, 4);
% refusals: a folder of the list that is not there, a list without files
verifyError(testCase, @() shSeries.fromFolder([a, fullfile(e, "gone")]), ...
    'shSeries:fromFolder:noFiles');
verifyError(testCase, @() shSeries.fromFolder([e, e]), 'shSeries:fromFolder:noFiles');
verifyError(testCase, @() shLowLevel.seriesFiles([a, fullfile(e, "gone")]), ...
    'shLowLevel:seriesFiles:noFolder');
end

function tf = cat2present(cat, id)
tf = cat([cat.id] == id).present;
end

function writeText(f, txt)
fid = fopen(f, 'w');
fwrite(fid, char(txt));
fclose(fid);
end

function t = readText(f)
fid = fopen(f, 'r');
t = string(fread(fid, '*char')');
fclose(fid);
end

function c = keepLocations(names, vars)
% restores the four retired locations' environment variables and
% preferences (read by nothing since v13.0.0; one test sets them to show it)
envs = strings(size(vars));
for k = 1:numel(vars), envs(k) = string(getenv(vars(k))); end
has = false(size(names)); vals = cell(size(names));
for k = 1:numel(names)
    has(k) = ispref('shAnalysis', char(names(k)));
    if has(k), vals{k} = getpref('shAnalysis', char(names(k))); end
end
c = onCleanup(@() restoreLocations(names, vars, envs, has, vals));
end

function restoreLocations(names, vars, envs, has, vals)
for k = 1:numel(vars), setenv(vars(k), envs(k)); end
for k = 1:numel(names)
    if has(k)
        setpref('shAnalysis', char(names(k)), vals{k});
    elseif ispref('shAnalysis', char(names(k)))
        rmpref('shAnalysis', char(names(k)));
    end
end
end

% ------------------------------------------------- tvANS option forwarding
function testFilterForwardsTvANSOptions(testCase)
%TESTFILTERFORWARDSTVANSOPTIONS ts.filter is the full single point of access.
%   The workflow guide has advertised
%   ts.filter("tvANS", Blocks="auto", VCEBands=[...]) since Edition 2 while
%   the method rejected the option (MATLAB:TooManyInputs). Pin the three
%   forwarded tuning options AND the "[] does not override" contract, so
%   the defaults keep exactly one home (shLowLevel.tvANSFilter).
rng(11);
L = 6; T = 30; n1 = L + 1;
tY = 2019 + (0:T-1)'/12;
mL = tril(true(n1)); mL1 = mL; mL1(:, 1) = false;
Cs = zeros(n1, n1, T); Ss = Cs;
for t = 1:T
    Cs(:,:,t) = (mL .* randn(n1)) * 1e-9 + (mL * 2e-9) * cos(2*pi*tY(t));
    Ss(:,:,t) = (mL1 .* randn(n1)) * 1e-9;
end
ts = shSeries(Cs, Ss = Ss, Epochs = tY);

% 1. the three options are accepted (this is what used to throw)
[tsB, ~, infoB] = ts.filter("tvANS", Blocks = "on", VCEBands = [0 3 7]);
verifyClass(testCase, tsB, 'shSeries');
verifySize(testCase, tsB.Cs, [n1 n1 T]);

% 2. banding actually reaches tvANSFilter: the banded run must differ from
%    the unbanded one (a silently dropped option would give equality)
[tsU, ~, infoU] = ts.filter("tvANS", Blocks = "on");
verifyTrue(testCase, max(abs(tsB.Cs(:) - tsU.Cs(:))) > 0);
verifyTrue(testCase, isfield(infoB, 'sigmaXfres') && ...
    isfield(infoU, 'sigmaXfres'));

% 3. [] means "do not override": explicit empties reproduce the defaults
%    bit for bit, so no default is duplicated in shSeries
tsE = ts.filter("tvANS", Blocks = "on", Shrinkage = [], ...
    VCEMinDegree = [], VCEBands = []);
verifyEqual(testCase, tsE.Cs, tsU.Cs);
verifyEqual(testCase, tsE.Ss, tsU.Ss);

% 4. Shrinkage and VCEMinDegree are forwarded too
tsS = ts.filter("tvANS", Blocks = "on", Shrinkage = 0.5);
verifyTrue(testCase, max(abs(tsS.Cs(:) - tsU.Cs(:))) > 0);
tsV = ts.filter("tvANS", Blocks = "on", VCEMinDegree = 2);
verifyTrue(testCase, max(abs(tsV.Cs(:) - tsU.Cs(:))) > 0);

% 5. scalar validators still bite
verifyError(testCase, @() ts.filter("tvANS", Shrinkage = [0.1 0.2]), ...
    'shLowLevel:options:badSize');

% 6. the low-level entry point rejects banding off the block path -
%    the forwarded option must not swallow that guard
verifyError(testCase, ...
    @() ts.filter("tvANS", Blocks = "off", VCEBands = [0 3 7]), ...
    'shLowLevel:tvANSFilter:bandsNeedBlocks');
end

% --------------------------------------------- documentation-metadata sync
function testVersionMetadataIsConsistent(testCase)
%TESTVERSIONMETADATAISCONSISTENT One version, parsed from Contents.m.
%   Contents.m is the single source of truth (five bugs died from
%   hardcoded version strings). CITATION.cff, the CHANGELOG top section
%   and the generated API reference must agree with it, and ver() must
%   report a short product name rather than a truncated sentence.
root = fileparts(fileparts(mfilename('fullpath')));
v = shLowLevel.version();
verifyMatches(testCase, v.Version, '^\d+\.\d+\.\d+$');

cff = string(fileread(fullfile(root, 'CITATION.cff')));
tok = regexp(cff, 'version:\s*"([^"]+)"', 'tokens', 'once');
verifyEqual(testCase, string(tok{1}), v.Version, ...
    'CITATION.cff version must match Contents.m');

chg = string(fileread(fullfile(root, 'CHANGELOG.md')));
tok = regexp(chg, '##\s*\[([^\]]+)\]', 'tokens', 'once');
verifyEqual(testCase, string(tok{1}), v.Version, ...
    'the top CHANGELOG section must be the current version');
openSec = regexp(chg, '^##\s*\[[^\]]+\]\s*-\s*Unreleased', ...
    'match', 'lineanchors');
verifyEmpty(testCase, openSec, ...
    'a tagged release must not leave "Unreleased" sections behind');

api = string(fileread(fullfile(root, 'html', 'apiReference.html')));
verifyTrue(testCase, contains(api, "API reference (v" + v.Version + ")"), ...
    'html/apiReference.html is stale - regenerate it');

% ver() name: short, no version number, no dangling sentence. Read from
% the Contents.m of the tree under test, the two lines ver() reports
% (line 1 the name, line 2 "Version <v> ..."): ver() itself searches the
% whole path and also finds an installed copy beside a scratch clone,
% which made this check red on the owner's machine for a reason that is
% not the tree's (14.0.2).
lines = splitlines(string(fileread(fullfile(root, 'Contents.m'))));
name = strtrim(extractAfter(lines(1), "%"));
vTok = regexp(lines(2), '^%\s*Version\s+(\S+)', 'tokens', 'once');
verifyNotEmpty(testCase, vTok, 'line 2 of Contents.m must read "% Version <v> ..."');
verifyEqual(testCase, string(vTok{1}), v.Version);
verifyLessThan(testCase, strlength(name), 60);
verifyFalse(testCase, contains(name, digitsPattern));
end

function testHelpBrowserTocIsComplete(testCase)
%TESTHELPBROWSERTOCISCOMPLETE Every help page is reachable from helptoc.xml.
%   Eleven pages were orphaned (invisible in the Help browser) while the
%   files sat in html/. Both directions are pinned: no orphan pages, no
%   dead targets.
root = fileparts(fileparts(mfilename('fullpath')));
hdir = fullfile(root, 'html');
toc = string(fileread(fullfile(hdir, 'helptoc.xml')));
tk = regexp(toc, 'target="([^"]+)"', 'tokens');
targets = unique(string(cellfun(@(c) c{1}, tk, 'UniformOutput', false)));
d = dir(fullfile(hdir, '*.html'));
files = string({d.name}');
verifyEmpty(testCase, setdiff(files, targets), ...
    'help pages missing from helptoc.xml');
% A target may name a page in a subfolder: html/ref/ holds one generated
% page per entity (WP6) and is represented in the TOC by its index, so
% resolve every target against html/ instead of matching bare names. The
% generated pages themselves are gated by tools/dev/refpages_audit.py.
exists = arrayfun(@(t) isfile(fullfile(hdir, t)), targets);
verifyEmpty(testCase, targets(~exists), ...
    'helptoc.xml points at files that do not exist');
% the removed compat/ folder must not be advertised anywhere as current
lp = string(fileread(fullfile(hdir, 'shAnalysis.html')));
verifyFalse(testCase, contains(lp, "remains available"), ...
    'the landing page still advertises the removed compat/ folder');
cm = string(fileread(fullfile(root, 'Contents.m')));
verifyFalse(testCase, contains(cm, "folder compat/, add to path"), ...
    'Contents.m still advertises the removed compat/ folder');
end

% ------------------------------------------------ in-file help completeness
function testHelpHasNoPlaceholders(testCase)
%TESTHELPHASNOPLACEHOLDERS No option is documented as "see arguments block".
%   58 name-value options across 23 entities used to be "documented" with
%   a pointer to the code, so `help` said nothing while the generated
%   apiReference.html showed size, type and default. Pin that to zero:
%   the in-file help is the primary source, not a redirect.
root = fileparts(fileparts(mfilename('fullpath')));
files = [ ...
    string(fullfile(root, {'shCoefficients.m', 'shSeries.m', ...
                           'shClimatology.m', 'setup_shAnalysis.m'})), ...
    string(fullfile(root, '+shLowLevel', {dir(fullfile(root, ...
        '+shLowLevel', '*.m')).name}))];
bad = strings(0, 1);
for f = files
    if ~isfile(f), continue; end
    txt = string(fileread(f));
    if contains(txt, "see arguments block")
        bad(end+1) = f; %#ok<AGROW>
    end
end
verifyEmpty(testCase, bad, sprintf( ...
    'placeholder help ("see arguments block") in: %s', ...
    strjoin(bad, ', ')));
end

% -------------------------------------------------- documentation sync gate
function testDocSyncAuditIsWired(testCase)
%TESTDOCSYNCAUDITISWIRED The sixth gate exists and runs in CI.
%   The five older gates were all green while the API reference was
%   stale, eleven help pages were unreachable and the guide advertised a
%   call that threw. tools/doc_sync_audit.py closes that hole, so pin
%   that it is present and actually wired into the required CI job -
%   a gate nobody runs is not a gate.
root = fileparts(fileparts(mfilename('fullpath')));
gate = fullfile(root, 'tools', 'doc_sync_audit.py');
verifyTrue(testCase, isfile(gate), 'tools/doc_sync_audit.py is missing');

wf = fullfile(root, '.github', 'workflows', 'ci.yml');
assumeTrue(testCase, isfile(wf), 'no workflow file in this checkout');
txt = string(fileread(wf));
verifyTrue(testCase, contains(txt, "tools/doc_sync_audit.py"), ...
    'doc_sync_audit.py is not run by the CI workflow');
% it must run BEFORE MATLAB: a python gate that only fires after the
% toolbox is up wastes the fast feedback it exists for.
% Match the STEP, not the bare action id. A header comment naming the
% action put that id at byte 913 while the gate sat at 3399, so this
% check read the prose as the MATLAB step and failed a workflow whose
% step order was correct throughout (2026-09-05). The 'uses: ' prefix
% cannot occur in a comment, so only the real step matches.
%
% THE ANCHOR MOVED (2026-09-06). It used to be setup-matlab, which has
% been removed: its condition was false for every leg the matrix
% produces, so it had been skipped on every run, and it could not have
% worked anyway on a private repository. Anchoring on a step that no
% longer exists made this check fail with 'must run before the MATLAB
% setup step' on a workflow whose order was correct - the same false
% report as 2026-09-05, from the opposite cause.
%
% The anchor is now the FIRST step that touches MATLAB at all, whichever
% it is: the shared probe action or any matlab-actions step. Taking the
% minimum means a reordering cannot slip the gate behind MATLAB by
% introducing a new first step.
iGate = strfind(txt, "tools/doc_sync_audit.py");
% Since 11.0.2 (2026-12-09) the gates are the `script:` of the shared
% local workflow, which runs them in Git Bash BEFORE its MATLAB steps:
% the gate must sit between the `script: |` and the `command: |` of that
% call, and no matlab-actions step may come first in this file.
iScript = strfind(txt, "      script: |");
iCmd = strfind(txt, "      command: |");
iML = [strfind(txt, "uses: matlab-actions/"), ...
       strfind(txt, "uses: astrobayer/ci-actions/matlab-probe")];
verifyTrue(testCase, ~isempty(iGate) && ~isempty(iScript) && ~isempty(iCmd) ...
    && iScript(1) < iGate(1) && iGate(1) < iCmd(1) ...
    && (isempty(iML) || iGate(1) < min(iML)), ...
    'doc_sync_audit.py must run before the first MATLAB step');
end

% ------------------------------------------------------------- safeMove
function testSafeMoveContract(testCase)
%TESTSAFEMOVECONTRACT The fetchers' final swap: verify, retry, report.
%   safeMove replaces a bare movefile in all six fetchers. It must move
%   the file, VERIFY the outcome rather than trust the status flag,
%   retry a configurable number of times, and fail with an actionable
%   identifier rather than a bare OS message.
d = tempname;
mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
src = fullfile(d, 'a.bin');
dst = fullfile(d, 'b.bin');

% happy path: one attempt, file actually moved
writematrix(magic(4), src, 'FileType', 'text');
n = shLowLevel.safeMove(src, dst);
verifyEqual(testCase, n, 1);
verifyTrue(testCase, isfile(dst));
verifyFalse(testCase, isfile(src));

% overwriting an existing destination is the normal fetcher case
writematrix(magic(3), src, 'FileType', 'text');
verifyEqual(testCase, shLowLevel.safeMove(src, dst), 1);
verifyEqual(testCase, readmatrix(dst, 'FileType', 'text'), magic(3));

% a missing source is a caller bug, not a lock: say so immediately
verifyError(testCase, @() shLowLevel.safeMove(fullfile(d, 'nope'), dst), ...
    'shLowLevel:safeMove:noSource');

% a missing destination folder cannot be cured by waiting: report it
% at once, and do not blame a scanner for a caller bug
writematrix(1, src, 'FileType', 'text');
bad = fullfile(d, 'no_such_dir', 'c.bin');
t0 = tic;
verifyError(testCase, @() shLowLevel.safeMove(src, bad), ...
    'shLowLevel:safeMove:noDestFolder');
verifyLessThan(testCase, toc(t0), 1, ...
    'an impossible move must not spend the retry budget');
verifyTrue(testCase, isfile(src), ...
    'a failed move must leave the source in place');
end


function testSafeMoveSurvivesALockedDestination(testCase)
%TESTSAFEMOVESURVIVESALOCKEDDESTINATION The case this function exists for.
%   On Windows an antivirus or sync client holds a freshly written file
%   for a moment and movefile fails with a sharing violation. Reproduced
%   here by keeping the destination open and releasing it from a timer
%   while safeMove retries.
%
%   This is the ONLY test of the retry loop, deliberately. POSIX renames
%   over open files, and permission tricks do not substitute: the CI
%   runner is root, so a read-only destination folder does not block it
%   either (tried; the move succeeded). Rather than fake a failure on
%   Linux, the loop is tested on the platform whose behaviour it exists
%   for - which is also the acceptance machine.
assumeTrue(testCase, ispc, ...
    'file locking during a move is Windows behaviour');
d = tempname;
mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
src = fullfile(d, 'a.bin');
dst = fullfile(d, 'b.bin');
writematrix(magic(4), src, 'FileType', 'text');
fid = fopen(dst, 'w');
fwrite(fid, 'held by a scanner');
verifyFalse(testCase, movefile(src, dst, 'f'), ...
    'the destination is not actually locked - test cannot conclude');

% Retries = 0 is a plain movefile: it must fail against the held file,
% spend no time waiting, and leave the source in place
t0 = tic;
verifyError(testCase, @() shLowLevel.safeMove(src, dst, Retries = 0), ...
    'shLowLevel:safeMove:locked');
verifyLessThan(testCase, toc(t0), 1);
verifyTrue(testCase, isfile(src), ...
    'a failed move must leave the source in place');

% with retries, the lock is outlived: released at 0.4 s from a timer
rel = timer('StartDelay', 0.4, 'TimerFcn', @(~, ~) fclose(fid));
clT = onCleanup(@() delete(rel)); %#ok<NASGU>
start(rel);
t0 = tic;
n = shLowLevel.safeMove(src, dst, BaseDelay = 0.15, Retries = 6);
verifyGreaterThan(testCase, n, 1, ...
    'the first attempt must have failed against the held file');
verifyGreaterThanOrEqual(testCase, toc(t0), 0.15);   % backoff was spent
verifyTrue(testCase, isfile(dst));
verifyFalse(testCase, isfile(src));
end

% ------------------------------------- correction tables trail the data
function testStandardChainHandlesTrailingCorrectionTables(testCase)
%TESTSTANDARDCHAINHANDLESTRAILINGCORRECTIONTABLES The newest months.
%   TN-13 and TN-14 are published weeks after the monthly solutions, so
%   the newest one or two epochs of a fresh series are ALWAYS uncovered.
%   The chain used to stop with "No TN-13 entry within 0.050 yr", which
%   made routine use of an up-to-date series impossible. Uncovered
%   epochs are now dropped and the fact recorded in the report.
dd = shxTestDataDir();
fol = tempname;
mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>

% one solution the tables cover, and one far in the future that no
% table can reach - the situation a fresh download produces
% epoch is read-only on the value class; a series takes its epochs from
% the ITSG-style filename, which is also how a real folder works
g = shCoefficients.read(fullfile(dd, 'ITSG-Grace2018_n60_2008-04.gfc'));
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'), Sidecar = false);
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2099-07.gfc'), Sidecar = false);

tn14 = fullfile(dd, 'TN-14_C30_C20_SLR_GSFC.txt');
tn13 = fullfile(dd, 'TN-13_GEOC_CSR_RL06.3.txt');

[ts, rep] = shLowLevel.standardChain(fol, TN14File = tn14, ...
    Degree1File = tn13, Filter = "none", Quiet = true);
verifyEqual(testCase, ts.nEpochs, 1, ...
    'the uncovered epoch must be dropped, not carried uncorrected');
verifyLessThan(testCase, ts.epochs, 2099);
verifyTrue(testCase, any(contains(rep.steps, "dropped")), ...
    'a dropped epoch must be visible in the provenance report');

% the old behaviour is still available for anyone who wants it
verifyError(testCase, @() shLowLevel.standardChain(fol, ...
    TN14File = tn14, Degree1File = tn13, Filter = "none", ...
    OnMissing = "error", Quiet = true), ...
    'shLowLevel:standardChain:uncoveredEpochs');

% a series with no overlap at all is a different mistake and says so
folF = tempname;
mkdir(folF);
clF = onCleanup(@() rmIfFolder(folF)); %#ok<NASGU>
g.write(fullfile(folF, 'ITSG-Grace2018_n60_2099-07.gfc'), Sidecar = false);
verifyError(testCase, @() shLowLevel.standardChain(folF, ...
    TN14File = tn14, Degree1File = tn13, Filter = "none", ...
    Quiet = true), 'shLowLevel:standardChain:noCoveredEpochs');
end

function testProvenanceSidecarsDoNotBreakTheRoundTrip(testCase)
%TESTPROVENANCESIDECARSDONOTBREAKTHEROUNDTRIP Write a folder, read it back.
%   writeGFC drops "<file>.gfc.provenance.json" beside every export, and
%   the read pattern has to be loose enough for ".gfc.gz" - so "*.gfc*"
%   matched the sidecars and a folder written BY the toolbox could not be
%   read back BY the toolbox. Also pins that the class API can switch the
%   sidecar off, which it previously could not.
dd = shxTestDataDir();
fol = tempname;
mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
g = shCoefficients.read(fullfile(dd, 'ITSG-Grace2018_n60_2008-04.gfc'));

g.write(fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'));   % sidecar on
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2009-04.gfc'));
verifyTrue(testCase, isfile(fullfile(fol, ...
    'ITSG-Grace2018_n60_2008-04.gfc.provenance.json')), ...
    'the sidecar is expected - this test is about reading past it');

ts = shSeries.fromFolder(fol);
verifyEqual(testCase, ts.nEpochs, 2, ...
    'sidecars must not be read as solutions');
verifyEqual(testCase, sort(ts.epochs(:)), [2008.292; 2009.292], ...
    'AbsTol', 0.01);

% and the class API can suppress it
g.write(fullfile(fol, 'plain.gfc'), Sidecar = false);
verifyFalse(testCase, isfile(fullfile(fol, 'plain.gfc.provenance.json')));
end

% ------------------------------------------------- generated tutorials
function testMakeTutorialsFollowsTheRegistry(testCase)
%TESTMAKETUTORIALSFOLLOWSTHEREGISTRY Tutorials are generated, not curated.
%   demo_shAnalysis is the single source of truth for what the toolbox
%   demonstrates. A parallel set of hand-written tutorials would drift
%   from it within a release - and .mlx is a binary zip, so the drift
%   would not even show in a diff. Pin that every case gets a tutorial
%   and that the content comes from the registry.
d = tempname;
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>

out = shLowLevel.makeTutorials(Dest = d, Cases = ["D01" "D05"], ...
    Convert = false, Quiet = true);
verifyEqual(testCase, numel(out.files), 2);
verifyEmpty(testCase, out.mlx);
verifyTrue(testCase, all(isfile(out.files)));

reg = demo_shAnalysis("list");
r1 = reg(string({reg.id}) == "D01");
txt = string(fileread(out.files(1)));
verifyTrue(testCase, contains(txt, r1.title), ...
    'the title must come from the registry');
verifyTrue(testCase, contains(txt, r1.fns), ...
    'the function list must come from the registry');
verifyTrue(testCase, contains(txt, "demo_shAnalysis(""D01"""), ...
    'the tutorial must actually run its case');
verifyTrue(testCase, startsWith(txt, "%%"), ...
    'Live Editor section markers are what make this a live script');
verifyTrue(testCase, contains(txt, "overwritten on the next run"), ...
    'a generated file must say it is generated');

% "all" covers every registered case, one file each
outAll = shLowLevel.makeTutorials(Dest = d, Convert = false, Quiet = true);
verifyEqual(testCase, numel(outAll.files), numel(reg));

verifyError(testCase, @() shLowLevel.makeTutorials(Dest = d, ...
    Cases = "D99", Convert = false, Quiet = true), ...
    'shLowLevel:makeTutorials:unknownCase');
end

function testGravisChainsContract(testCase)
%TESTGRAVISCHAINSCONTRACT v3.8.8 chains fail loudly on missing pieces.
kn = [(0:4)', zeros(5,1)];
tmp = tempname; mkdir(tmp);
cl = onCleanup(@() rmdir(tmp, 's'));
% kn is required - no frame is assumed
verifyError(testCase, @() shLowLevel.greenlandChain(tmp, tmp), ...
    'shLowLevel:gravisRegionChain:noKn');
verifyError(testCase, @() shLowLevel.twsChain(tmp, tmp), ...
    'shLowLevel:twsChain:noKn');
% an empty series folder fails loudly at the first stage (the aux-file
% check with its fetch hint sits behind the series read by design)
% shSeries.fromFolder asserts isfolder and then DELEGATES to
% shSeries.read: tmp exists, so the isfolder guard passes and the empty
% folder is caught by read's pattern check. Which guard fires depends on
% the input, not only on which function is called (v5.0.1).
verifyError(testCase, @() shLowLevel.twsChain(tmp, tmp, kn = kn), ...
    'shSeries:read:noFiles');
verifyError(testCase, @() shLowLevel.gravisL2B(tmp, tmp), ...
    'shSeries:read:noFiles');
end

function testGravisChainsRealData(testCase)
%TESTGRAVISCHAINSREALDATA Realdata science anchor: twsChain must
%   reproduce the validated Amazonas numbers (guide V8) on the real
%   series. The numbers belong to the 252 months to 2025.96 that the
%   GravIS portal series was compared over; SpanEnd keeps the test on
%   that span while the downloaded series grows (v5.31.3; 259 months
%   moved the amplitude by 0.02 cm, a span of 247 by 0.09 cm).
% v13.0.0: the data come from the pool runTest_shAnalysis("deep",
% DataPool = POOL) names (DATAPOOL for the run) and from nothing else:
% GravityField/GravIS, GravityField/DDK and the COST-G RL02.1 GSM
% series twsChain reads (gravisL2B's "GSM-2_*.gfc*"). Without them the
% test is filtered
gf = shLowLevel.dataLocation("GravisFolder");
df = shLowLevel.dataLocation("DDKFolder");
assumeTrue(testCase, strlength(gf) > 0 && strlength(df) > 0, ...
    ['needs <pool>/GravityField/GravIS and <pool>/GravityField/DDK: run ' ...
     'runTest_shAnalysis("deep", DataPool = POOL) on a pool that holds ' ...
     'them (shLowLevel.downloadData("gravis" | "ddk", DataPool = POOL))']);
% the series the anchor was measured on: COST-G RL02.1, GRACE and GRACE-FO,
% in the folder downloadData("icgem", ...) gives it (the RL01 and RL02
% folders are GRACE-FO only and miss the 252 months to 2025.96)
sf = string(fullfile(char(shLowLevel.dataFolder()), 'series', ...
    '02_COST-G__COST-G_Grace-Grace-FO_RL02.1'));
assumeTrue(testCase, isfolder(sf) && ...
    ~isempty(shLowLevel.seriesFiles(sf, Pattern = "GSM-2_*.gfc*")), ...
    ['no GSM-2_*.gfc* in <pool>/GravityField/series/' ...
     '02_COST-G__COST-G_Grace-Grace-FO_RL02.1 (the COST-G series the ' ...
     'anchor was measured on): shLowLevel.downloadData("icgem", ' ...
     '"COST-G_Grace-Grace-FO_RL02.1", DataPool = POOL)']);
kn = readmatrix(fullfile(shxTestDataDir(), ...
    'loadLoveNumbers_Gegout97.txt'), FileType = 'text', NumHeaderLines = 2);
out = shLowLevel.twsChain(sf, gf, kn = kn, DDKFolder = df, ...
    Basins = "Amazonas", SpanEnd = 2025.96, Quiet = true);
testCase.log(1, sprintf('%d months, %.3f to %.3f', numel(out.epochs), ...
    out.epochs(1), out.epochs(end)));
verifyEqual(testCase, out.trend(1), 0.01, AbsTol = 0.05);
verifyEqual(testCase, out.annualAmp(1), 20.6, AbsTol = 0.5);
end

% ------------------------------------ mean/select period contract (v3.29.0)
function testMeanPeriodContract(testCase)
t = 2004 + ((0:35)' + 0.5)/12;
ts = shSeries(ones(3,3,36), Ss = zeros(3,3,36), Epochs = t);
verifyError(testCase, @() ts.mean(Range = [2010 2011]), ...
    'shSeries:mean:emptyRange');
verifyError(testCase, @() ts.mean(Range = [2006 2004]), ...
    'shSeries:range:badRange');
verifyError(testCase, @() ts.mean(Range = [2004 2007], MinEpochs = 99), ...
    'shSeries:mean:tooFewEpochs');
% "model" needs 6 + 2K epochs inside the window
verifyError(testCase, @() ts.mean(Range = [2004 2004.4], ...
    Estimator = "model"), 'shSeries:mean:tooFewEpochs');
verifyError(testCase, @() ts.select([1 2], Range = [2004 2005]), ...
    'shSeries:select:badInput');
verifyError(testCase, @() ts.mean(Estimator = "voronoi"), ?MException);
end

function testSelectAmbiguousRangeWarns(testCase)
% on a daily series [2004 2010] is a valid INDEX pair as well as a window
T = 2600;
t = 2003 + (0:T-1)'/365.25;
ts = shSeries(zeros(3,3,T), Ss = zeros(3,3,T), Epochs = t);
verifyGreaterThan(testCase, max(t), 2010);
verifyWarning(testCase, @() ts.select([2004 2010]), ...
    'shSeries:select:ambiguousRange');
w = warning('off', 'shSeries:select:ambiguousRange');
restore = onCleanup(@() warning(w));
idx = ts.select([2004 2010]);
verifyEqual(testCase, idx.nEpochs, 2);            % indices, as documented
win = ts.select(Range = [2004 2010]);
verifyEqual(testCase, win.nEpochs, nnz(t >= 2004 & t <= 2010));
verifyGreaterThan(testCase, win.nEpochs, 2000);
end

% --------------------------------- NEU gradient (v3.30.0)
function testGradientContract(testCase)
%TESTGRADIENTCONTRACT the invariants a particle animation depends on:
%   points and grid agree, the two unit conventions differ by exactly r,
%   the east component is NaN where east does not exist, and a zonal
%   field has an east gradient of exactly zero (not "small").
rng(31);
L = 8; n1 = L + 1;
C = tril(randn(n1)) * 1e-10;
S = tril(randn(n1), -1) * 1e-10; S(:, 1) = 0;
GM = 3.986004415e14; R = 6378136.3;
lat = [-60, -12.5, 33, 71]; lon = [0, 47, 190, 359.5];

% points reproduces the grid diagonal exactly (same code path, same data)
gg = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon);
gp = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Mode = "points");
verifyEqual(testCase, size(gg.north), [numel(lat), numel(lon)]);
verifyEqual(testCase, size(gp.north), [numel(lat), 1]);
for k = 1:numel(lat)
    verifyEqual(testCase, gp.north(k), gg.north(k, k), 'RelTol', 1e-13);
    verifyEqual(testCase, gp.east(k), gg.east(k, k), 'RelTol', 1e-13);
end

% perRadian is r times perMeter in EVERY component, up included
a = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Quantity = "potential");
b = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, ...
    Quantity = "potential", Units = "perRadian");
for f = ["north", "east", "up"]
    verifyEqual(testCase, b.(f), R * a.(f), 'RelTol', 1e-13);
end

% the pole: east does not exist, north does. Without the guard the
% cos(phi) division returns a finite, meaningless number.
gpole = shLowLevel.shSynthesisGradient(C, S, GM, R, [90, -90, 45], lon);
verifyTrue(testCase, all(isnan(gpole.east(1, :))));
verifyTrue(testCase, all(isnan(gpole.east(2, :))));
verifyTrue(testCase, all(isfinite(gpole.east(3, :))));
verifyTrue(testCase, all(isfinite(gpole.north(:))));

% a zonal field has NO east gradient - exactly zero, not nearly
Cz = zeros(3); Sz = zeros(3); Cz(3, 1) = 1;                % C_20
gz = shLowLevel.shSynthesisGradient(Cz, Sz, GM, R, [-45 0 45], lon, ...
    Quantity = "none");
verifyEqual(testCase, gz.east, zeros(3, numel(lon)));
verifyTrue(testCase, any(abs(gz.north(:)) > 0));
end

function testGradientSurfaceQuantitiesHaveNoUp(testCase)
%TESTGRADIENTSURFACEQUANTITIESHAVENOUP an EWH one kilometre up is not a
%   smaller EWH, it is nothing. The up component is EMPTY for surface
%   quantities - empty fails at first use, a NaN field would be plotted.
L = 6; n1 = L + 1;
C = tril(ones(n1)) * 1e-10; S = zeros(n1);
GM = 3.986004415e14; R = 6378136.3;
kn = -0.3 * (1 - exp(-(0:L)'/3));
hn = -1.0 * ones(n1, 1);
lat = -60:30:60; lon = 0:90:270;
for q = ["none", "geoid", "ewh", "surface_density", "bottom_pressure", ...
         "deformation_up"]
    [g, info] = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, ...
        Quantity = q, kn = kn, hn = hn);
    verifyEmpty(testCase, g.up, sprintf('%s must have no up component', q));
    verifyFalse(testCase, info.hasUp);
    verifyEqual(testCase, size(g.north), [numel(lat), numel(lon)]);
end
for q = ["potential", "gravity_anomaly", "gravity_disturbance", ...
         "gravity_gradient_rr"]
    [g, info] = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, ...
        Quantity = q);
    verifyTrue(testCase, info.hasUp);
    verifyEqual(testCase, size(g.up), [numel(lat), numel(lon)]);
end
% Height and d/dr are the same fact, so they are refused together
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, ...
    lat, lon, Quantity = "ewh", kn = kn, Height = 250e3), ...
    'shLowLevel:kernelFactors:heightInvalid');
% mass quantities still refuse to invent Love numbers
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, ...
    lat, lon, Quantity = "ewh"), 'shLowLevel:kernelFactors:missingLoveNumbers');
% and the input gates hold
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, ...
    lat, lon, Nmax = L + 3), 'shLowLevel:shSynthesisGradient:badInput');
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, ...
    [0 10 20], [0 10], Mode = "points"), 'shLowLevel:shSynthesisGradient:badInput');
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, ...
    [0 95], lon), 'MATLAB:validators:mustBeInRange');
end

function testGradientClassMethodMatchesCore(testCase)
%TESTGRADIENTCLASSMETHODMATCHESCORE the class method must be a pass-
%   through, not a second implementation - and its geodetic option must
%   convert the evaluation POINT, exactly as synthesis does.
rng(19);
L = 7; n1 = L + 1;
C = tril(randn(n1)) * 1e-10;
S = tril(randn(n1), -1) * 1e-10; S(:, 1) = 0;
g = shCoefficients(C, S);          % GM/R defaults are the toolbox's own
lat = [-40, 5, 52]; lon = [15, 200];
[a, ia] = g.gradient(lat, lon, Quantity = "potential");
b = shLowLevel.shSynthesisGradient(C, S, g.GM, g.R, lat, lon, ...
    Quantity = "potential");
for f = ["north", "east", "up"]
    verifyEqual(testCase, a.(f), b.(f));
end
verifyEqual(testCase, ia.quantity, "potential");
verifyTrue(testCase, ia.hasUp);
verifyEqual(testCase, ia.r, g.R);
% geodetic input is converted before evaluation
c = g.gradient(lat, lon, Quantity = "potential", LatType = "geodetic");
latGc = shLowLevel.geodetic2geocentric(lat);
d = shLowLevel.shSynthesisGradient(C, S, g.GM, g.R, latGc, lon, ...
    Quantity = "potential");
verifyEqual(testCase, c.north, d.north);
verifyGreaterThan(testCase, max(abs(c.north(:) - a.north(:))), 0);
end

% --------------------------------- geoMap bridge (v3.31.0)
function testToGridCarriesWhatTheNumbersAre(testCase)
%TESTTOGRIDCARRIESWHATTHENUMBERSARE the interface between this toolbox
%   and a cartographic one is numbers, which is right - but an array of
%   metres is an array of metres, and three things did not survive the
%   trip when it was measured end to end: the latitude convention, the
%   units and the product type. Each had to be retyped by a user who
%   could get it wrong with nothing noticing.
rng(77);
L = 6; n1 = L + 1;
C = tril(randn(n1)) * 1e-10;
S = tril(randn(n1), -1) * 1e-10; S(:, 1) = 0;
kn = -0.3 * (1 - exp(-(0:L)'/3));
g = shCoefficients(C, S, ProductType = "GSM", Name = "ITSG-Grace2018", ...
    Epoch = 2008.292);
lat = -80:20:80; lon = 0:45:315;

b = g.toGrid(lat, lon, Quantity = "ewh", kn = kn);
verifyEqual(testCase, size(b.Z), [numel(lat), numel(lon)]);
verifyEqual(testCase, b.lat, lat(:));            % column, as geo.grid wants
verifyEqual(testCase, b.lon, lon);               % row
verifyEqual(testCase, b.Units, "m");
verifyEqual(testCase, b.LatType, "geodetic");    % a map wants geodetic
verifyEqual(testCase, b.Quantity, "ewh");
verifyEqual(testCase, b.ProductType, "GSM");
verifyEqual(testCase, b.Name, "ITSG-Grace2018");
verifyEqual(testCase, b.Epoch, 2008.292);
verifyEqual(testCase, b.Nmax, L);
verifyTrue(testCase, contains(b.Source, "shAnalysis"));
verifyTrue(testCase, contains(b.Source, "GSM"));
verifyTrue(testCase, contains(b.Source, "geodetic"));

% the values are the synthesis, unchanged - the bridge adds no arithmetic
Z = g.synthesis(lat, lon, Quantity = "ewh", kn = kn, LatType = "geodetic");
verifyEqual(testCase, b.Z, Z);
verifyEqual(testCase, b.Zmin, min(Z(:)));
verifyEqual(testCase, b.Zmax, max(Z(:)));

% units follow the quantity, they are not a property of the bridge
bp = g.toGrid(lat, lon, Quantity = "potential");
verifyEqual(testCase, bp.Units, "m^2/s^2");
bs = g.toGrid(lat, lon, Quantity = "surface_density", kn = kn);
verifyEqual(testCase, bs.Units, "kg/m^2");
end

function testToGridFieldKindIsReadOffDegreeZero(testCase)
%TESTTOGRIDFIELDKINDISREADOFFDEGREEZERO a full field and a residual are
%   indistinguishable by units - measured: twelve GSM solutions meaned
%   and synthesized to EWH give 1.16e7 m, the static field expressed as
%   water, which a symmetric colour scale renders as one flat colour.
%   C(1,1) tells them apart as an IDENTITY, not a guess: exactly 1 for a
%   field carrying the total mass, 0 for a residual.
L = 5; n1 = L + 1;
kn = -0.3 * (1 - exp(-(0:L)'/3));
lat = -60:30:60; lon = 0:90:270;

Cres = zeros(n1); Cres(3, 1) = 1e-10;
gRes = shCoefficients(Cres, zeros(n1));
bRes = gRes.toGrid(lat, lon, Quantity = "geoid");
verifyEqual(testCase, bRes.FieldKind, "anomaly");
verifyEqual(testCase, bRes.C00, 0);

Cfull = Cres; Cfull(1, 1) = 1;
gFull = shCoefficients(Cfull, zeros(n1));
bFull = gFull.toGrid(lat, lon, Quantity = "geoid");
verifyEqual(testCase, bFull.FieldKind, "full");

Codd = Cres; Codd(1, 1) = 0.5;
gOdd = shCoefficients(Codd, zeros(n1));
bOdd = gOdd.toGrid(lat, lon, Quantity = "geoid");
verifyEqual(testCase, bOdd.FieldKind, "unknown", ...
    'in between is reported, not decided');

% a MASS quantity from a full field is the one case worth interrupting for
verifyWarning(testCase, @() gFull.toGrid(lat, lon, Quantity = "ewh", ...
    kn = kn), 'shLowLevel:gridHandover:fullFieldAsMass');
% ... and geoid from a full field is legitimate, so it must stay silent.
% The warning is deliberately NOT disabled here - a suppressed warning
% would make verifyWarningFree pass whatever the code did.
verifyWarningFree(testCase, @() gFull.toGrid(lat, lon, Quantity = "geoid"));
end

function testSeriesToGridStacksWithOneColourScale(testCase)
%TESTSERIESTOGRIDSTACKSWITHONECOLOURSCALE Zmin/Zmax are taken over the
%   WHOLE stack. An animation drawn with a per-frame scale shows the
%   scale changing and the signal not, which is how 240 honest maps
%   become a misleading film.
rng(1212);
L = 5; n1 = L + 1; T = 4;
Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
for k = 1:T
    Cs(:, :, k) = tril(randn(n1)) * 1e-10 * k;
    Ss(:, :, k) = tril(randn(n1), -1) * 1e-10;
end
ts = shSeries(Cs, Ss = Ss, Epochs = (2008:2008+T-1)', ProductType = "GSM");
kn = -0.3 * (1 - exp(-(0:L)'/3));
lat = -60:30:60; lon = 0:90:270;

b = ts.toGrid(lat, lon, Quantity = "ewh", kn = kn);
verifyEqual(testCase, size(b.Z), [numel(lat), numel(lon), T]);
verifyEqual(testCase, b.Epoch, (2008:2008+T-1)');
verifyEqual(testCase, numel(b.C00), T);
verifyEqual(testCase, b.FieldKind, "anomaly");
verifyEqual(testCase, b.Zmin, min(b.Z(:)));
verifyEqual(testCase, b.Zmax, max(b.Z(:)));

% every frame equals the single-epoch bridge - no second implementation
for k = 1:T
    bk = ts.at(k).toGrid(lat, lon, Quantity = "ewh", kn = kn);
    verifyEqual(testCase, b.Z(:, :, k), bk.Z);
end

% the budget is a stated error, not a silent thrash
verifyError(testCase, @() ts.toGrid(-89.9:0.02:89.9, 0:0.02:359.98, ...
    Quantity = "geoid", MaxMemGB = 0.01), 'shSeries:toGrid:tooLarge');
end

% ---------------------------------------------------------------- A10 (v3.34.1)
% Contract-level coverage of package functions and class methods the audit
% found unnamed in any test: shipped paths, error identifiers, and the
% graphics handles the plot helpers promise.

function testShippedGravisFolderResolvesToTheShippedCopies(testCase)
% gravisDataFolder before 10.6.0 (removed in 11.0.0, which
% testWP28ShippedGravisFolder pins)
p = shLowLevel.shippedGravisFolder();
verifyClass(testCase, p, 'string');
verifyTrue(testCase, isfolder(p), 'the shipped data/gravis folder must exist');
% it is the folder the chains fall back to, so it must carry the basins
verifyTrue(testCase, isfile(fullfile(p, 'basins_AIS.json')) || ...
                     isfile(fullfile(p, 'basins_GIS.json')), ...
    'no GravIS basin polygon found in the shipped folder');
% derived from the package location, never hardcoded: it must sit next to
% the +shLowLevel folder this very function was loaded from
verifyEqual(testCase, exist(char(p), 'dir'), 7);
end

function testAntarcticaChainRefusesToAssumeAFrame(testCase)
% "kn REQUIRED, the empty default errors: no frame is assumed". The guard
% runs before any file is touched, so a nonexistent folder still reaches it.
verifyError(testCase, @() shLowLevel.antarcticaChain("no_such_folder_here"), ...
    'shLowLevel:gravisRegionChain:noKn');
end

function testShSpectralCrossoverNeedsAnErrorSpectrum(testCase)
spec.degree = (0:10)';
spec.degAmplitude = ones(11, 1);
% no errAmplitude field: shDegreeRMS was called without sigmaC/sigmaS
verifyError(testCase, @() shLowLevel.shSpectralCrossover(spec), ...
    'shLowLevel:shSpectralCrossover:missingField');
end

function testPlotBasinSeriesReturnsAxesForTheStandardFigure(testCase)
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
rng(515);
t = (2003:1/12:2015)';
c = 100 * sin(2*pi*t) + 3 * randn(size(t));
s = 2 * ones(size(t));
h = shLowLevel.plotBasinSeries(t, c, s, Label = "test basin", Units = "Gt");
verifyTrue(testCase, isgraphics(h), 'plotBasinSeries must return a handle');
% sigma is documented as optional - [] means "no band", not an error
h2 = shLowLevel.plotBasinSeries(t, c, [], Trend = false);
verifyTrue(testCase, isgraphics(h2));
% and a gap wider than GapThreshold is hatched rather than interpolated
tGap = [t(1:60); t(90:end)];
cGap = [c(1:60); c(90:end)];
h3 = shLowLevel.plotBasinSeries(tGap, cGap, []);
verifyTrue(testCase, isgraphics(h3));
end

function testPlotCovarianceDrawsBothTypes(testCase)
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
rng(516);
idx = shLowLevel.shIndex(6);
A = randn(idx.P);
M = A * A' + idx.P * eye(idx.P);        % symmetric positive definite
h = shLowLevel.plotCovariance(M, idx);
verifyTrue(testCase, isgraphics(h), 'plotCovariance must return a handle');
h2 = shLowLevel.plotCovariance(M, idx, Type = "covariance", BlockLines = false);
verifyTrue(testCase, isgraphics(h2));
verifyError(testCase, @() shLowLevel.plotCovariance(M, idx, Type = "nope"), ...
    'shLowLevel:options:notAllowed');
end

function testCoefficientSpectrumAndTriangleReturnHandles(testCase)
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
rng(517);
g = shCoefficients(tril(randn(13)) * 1e-9, tril(randn(13), -1) * 1e-9, ...
    Epoch = 2024.1);
verifyTrue(testCase, isgraphics(g.spectrum()));
verifyTrue(testCase, isgraphics(g.triangle()));
end

function testDispPrintsTheIdentifyingFacts(testCase)
rng(518);
g = shCoefficients(tril(randn(9)) * 1e-9, tril(randn(9), -1) * 1e-9, ...
    Epoch = 2024.1, Name = "unit test field");
out = evalc('disp(g)');
verifyTrue(testCase, contains(out, "shCoefficients"));
verifyTrue(testCase, contains(out, "unit test field"));
verifyTrue(testCase, contains(out, "nmax=8"));

n1 = 7;
T = 24;                    % climatology fits 6 parameters: it needs >= 6
Cs = zeros(n1, n1, T);  Ss = zeros(n1, n1, T);
for k = 1:T
    Cs(:, :, k) = tril(randn(n1));
    Ss(:, :, k) = tril(randn(n1), -1);
end
ts = shSeries(Cs, Ss = Ss, Epochs = 2015 + (0:T-1)'/12);
outTs = evalc('disp(ts)');
verifyTrue(testCase, contains(outTs, "shSeries"));
verifyTrue(testCase, contains(outTs, "T=24 epochs"));

clim = ts.climatology();
outC = evalc('disp(clim)');
verifyTrue(testCase, contains(outC, "shClimatology"));
end

function testCompareDelegatesToCompareSolutions(testCase)
rng(519);
n1 = 11;
C = tril(randn(n1)) * 1e-9;  S = tril(randn(n1), -1) * 1e-9;
gA = shCoefficients(C, S, Epoch = 2024.1);
gB = shCoefficients(C * 1.01, S * 1.01, Epoch = 2024.1);
lat = -80:20:80;  lon = 0:40:320;
rep = gA.compare(gB, LatDeg = lat, LonDeg = lon);
ref = shLowLevel.compareSolutions(gA, gB, LatDeg = lat, LonDeg = lon);
verifyEqual(testCase, rep.spatial.rmsd, ref.spatial.rmsd, 'RelTol', 1e-12);
verifyTrue(testCase, isfield(rep, 'spectral'));
verifyTrue(testCase, isfield(rep, 'spatial'));
% a field compared with itself has zero difference, whatever the grid
same = gA.compare(gA, LatDeg = lat, LonDeg = lon);
verifyEqual(testCase, same.spatial.rmsd, 0, 'AbsTol', 1e-18);

% shSeries.compare is a DIFFERENT delegate - shLowLevel.compareSeries -
% which prepends the object as the reference series.
% compareSeries needs >= 12 COMMON epochs (its own guard, line ~112) and
% fits trends and phase lags, so give it two full years rather than the
% bare minimum.
L = 6; T = 24;
Cs = zeros(L+1, L+1, T);  Ss = zeros(L+1, L+1, T);
for k = 1:T
    Cs(:, :, k) = tril(randn(L+1));
    Ss(:, :, k) = tril(randn(L+1), -1);
end
t = 2015 + (0:T-1)'/12;
tsA = shSeries(Cs, Ss = Ss, Epochs = t);
tsB = shSeries(Cs * 1.05, Ss = Ss * 1.05, Epochs = t);
idxS = shLowLevel.shIndex(L);
basis = zeros(idxS.P, 1);  basis(1) = 1;      % pick one coefficient
repTs = tsA.compare(tsB, Basin = basis, Idx = idxS, Names = ["A", "B"]);
verifyEqual(testCase, repTs.names, ["A", "B"]);
verifyEqual(testCase, size(repTs.y), [T 2]);
% column 1 is the reference - the object the method was called on
gA1 = tsA.at(1);
xA1 = shLowLevel.vecFromCS(gA1.C, gA1.S, idxS);
verifyEqual(testCase, repTs.y(1, 1), xA1(1), 'AbsTol', 1e-15);
% B is A scaled by 1.05 and the basin functional is linear, so column 2
% is that same multiple of column 1
verifyEqual(testCase, repTs.y(:, 2), 1.05 * repTs.y(:, 1), 'RelTol', 1e-12);
end

function testClimatologyFromCoefHonoursTheDocumentedRowLayout(testCase)
% COEF is (6+2K) x (2*Nc): rows are bias, trend, cosAnn, sinAnn, cosSemi,
% sinSemi, then the cos/sin pair of each extra period; columns 1:Nc are
% C(:) and Nc+1:2*Nc are S(:) of the flattened series. Each row is given a
% distinct constant here, so a row swapped in the mapping is visible.
n1 = 5;
Nc = n1^2;
ts = shSeries(zeros(n1, n1, 4), Ss = zeros(n1, n1, 4), ...
    Epochs = 2015 + (0:3)'/12);
coef = zeros(6, 2*Nc);
for r = 1:6
    coef(r, 1:Nc)     = r;            % the C half of row r
    coef(r, Nc+1:end) = -r;           % the S half of row r
end
clim = shClimatology.fromCoef(coef, 2016.0, ts);
verifyClass(testCase, clim, 'shClimatology');
verifyEqual(testCase, clim.t0, 2016.0);
verifyEqual(testCase, clim.biasC,    1 * ones(n1));
verifyEqual(testCase, clim.trendC,   2 * ones(n1));
verifyEqual(testCase, clim.cosAnnC,  3 * ones(n1));
verifyEqual(testCase, clim.sinAnnC,  4 * ones(n1));
verifyEqual(testCase, clim.cosSemiC, 5 * ones(n1));
verifyEqual(testCase, clim.sinSemiC, 6 * ones(n1));
verifyEqual(testCase, clim.biasS,   -1 * ones(n1));
verifyEqual(testCase, clim.sinSemiS, -6 * ones(n1));
% GM/R travel from the series, not from a hardcoded default
verifyEqual(testCase, clim.GM, ts.GM);
verifyEqual(testCase, clim.R, ts.R);

% K extra periods need exactly 6 + 2K rows - the assertion is documented
coefK = zeros(8, 2*Nc);
coefK(7, 1:Nc) = 7;                   % cos of the first extra period
coefK(8, 1:Nc) = 8;                   % sin of the first extra period
climK = shClimatology.fromCoef(coefK, 2016.0, ts, Periods = 1.5);
verifyEqual(testCase, climK.periods, 1.5);
verifyEqual(testCase, climK.extraCosC(:, :, 1), 7 * ones(n1));
verifyEqual(testCase, climK.extraSinC(:, :, 1), 8 * ones(n1));
verifyError(testCase, ...
    @() shClimatology.fromCoef(coef, 2016.0, ts, Periods = 1.5), ...
    'shClimatology:fromCoef:badInput');
end

% ---------------------------------------------------------------- WP1 (v4.0.0)
% The six v1-era functions now take arguments blocks with house-cased
% Name=value options. MATLAB matches Name-Value names case-insensitively,
% so the OLD lowercase spellings still reach the same option - that is
% measured, not assumed (tools/nv_casing_audit.py documents the probe).
% Only n0 -> Nmin is a real rename, and only the error identifiers are a
% breaking change. These tests pin both halves.

function testRenamedOptionsAreAcceptedInHouseCasing(testCase)
rng(4000);
L = 12;
C = tril(randn(L+1)) * 1e-9;  S = tril(randn(L+1), -1) * 1e-9;
GM = 3.986004415e14;  R = 6378136.3;
lat = -60:30:60;  lon = 0:60:300;

% shSynthesis: Quantity / Nmin / Nmax / Method
g1 = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = 'geoid', ...
    Nmin = 0, Nmax = L, Method = 'direct');
verifyEqual(testCase, size(g1), [numel(lat) numel(lon)]);
% since 14.0.0 (the common options engine) a name matches in its own casing
% only: the pre-4.0.0 spelling is refused, with the spelling to use
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, lat, lon, ...
    quantity = 'geoid', nmin = 0, nmax = L, method = 'direct'), ...
    'shLowLevel:options:unknownName');

% shDegreeRMS: R / Nmin / SigmaC / SigmaS
sC = abs(C) * 0.1;  sS = abs(S) * 0.1;
sd = shLowLevel.shDegreeRMS(C, S, R = R, Nmin = 2, SigmaC = sC, SigmaS = sS);
verifyTrue(testCase, isfield(sd, 'errAmplitude'));
verifyEqual(testCase, sd.R, R);
% Nmin zeroes the degrees below it, so degree 0 and 1 carry no variance
verifyEqual(testCase, sd.degVariance(1:2), [0; 0], 'AbsTol', 0);

% shDestripe: MinOrder / PolyOrder / WindowLength
[Cd, Sd] = shLowLevel.shDestripe(C, S, MinOrder = 8, PolyOrder = 3);
verifyEqual(testCase, Cd(:, 1:8), C(:, 1:8));
verifyEqual(testCase, Sd(:, 1:8), S(:, 1:8));

% shGaussianWeights: RadiusKm stays the sphere radius [km]
w1 = shLowLevel.shGaussianWeights(L, 400);
w2 = shLowLevel.shGaussianWeights(L, 400, RadiusKm = 6378.1363);
verifyEqual(testCase, w2, w1);

% shOrderRMS and shCoefficients.degreeRMS/crossover took N0; all three
% spectral entry points now spell the same concept Nmin
so = shLowLevel.shOrderRMS(C, S, Nmin = 2);
verifyTrue(testCase, isfield(so, 'ordVariance'));
end

function testRenamedOptionsMatchTheClassMethods(testCase)
% the class methods forward to the renamed options; a name that did not
% arrive would silently take the default, so compare the NUMBERS
rng(4001);
L = 10;
C = tril(randn(L+1)) * 1e-9;  S = tril(randn(L+1), -1) * 1e-9;
g = shCoefficients(C, S, SigmaC = abs(C)*0.1, SigmaS = abs(S)*0.1, ...
    Epoch = 2024.1);

sdClass = g.degreeRMS(Nmin = 2);
sdLow = shLowLevel.shDegreeRMS(C, S, R = g.R, Nmin = 2, ...
    SigmaC = g.sigmaC, SigmaS = g.sigmaS);
verifyEqual(testCase, sdClass.degVariance, sdLow.degVariance);
verifyEqual(testCase, sdClass.errAmplitude, sdLow.errAmplitude);

gd = g.destripe(MinOrder = 8, PolyOrder = 3);
[Cd, Sd] = shLowLevel.shDestripe(C, S, MinOrder = 8, PolyOrder = 3);
verifyEqual(testCase, gd.C, Cd);
verifyEqual(testCase, gd.S, Sd);
end

function testSynthesisPointsAutoPicksTheFasterPath(testCase)
%TESTSYNTHESISPOINTSAUTOPICKSTHEFASTERPATH v5.1.0: "auto" must DISPATCH,
%   not merely be accepted. The whole point of the option is that the
%   default is the faster summation for the calculation in hand, so the
%   rule itself is pinned: below ClenshawFrom "auto" IS "direct", at or
%   above it "auto" IS "clenshaw" - bitwise in both directions, because
%   auto only chooses, it does not compute.
%
%   This test deliberately pins the DISPATCH RULE and not the number: it
%   drives ClenshawFrom explicitly, so changing the default cannot
%   silently break it. That is exactly what it bought - the default moved
%   from 150 to 1 in v5.2.0, when benchPointsCrossover measured MATLAB
%   and found no crossover at all, and this test needed no edit.
%   testSynthesisPointsAutoIsClenshawByDefault pins the shipped number.
GM = 3.986004415e14; R = 6378136.3;
rng(33);
nmax = 12;
C = tril(randn(nmax+1)) * 1e-9; S = tril(randn(nmax+1), -1) * 1e-9;
n = 20;
la = linspace(-80, 80, n)'; lo = mod(11 * (1:n)', 360); rr = R + (1:n)' * 10;
% n = 20 points, threshold above it -> auto must be the direct path
aLo = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, ClenshawFrom = 50);
dir = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, Method = "direct");
verifyTrue(testCase, isequal(aLo, dir), ...
    'auto below ClenshawFrom must be exactly the direct path');
% same points, threshold at or below the count -> auto must be clenshaw
aHi = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, ClenshawFrom = n);
cle = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, Method = "clenshaw");
verifyTrue(testCase, isequal(aHi, cle), ...
    'auto at or above ClenshawFrom must be exactly the clenshaw path');
% and the two paths are genuinely different code, or the test above is
% vacuous - they agree numerically but must not be bit-identical here
verifyFalse(testCase, isequal(dir, cle), ...
    'direct and clenshaw returned identical bits: one path is not running');
% the option surface itself
verifyError(testCase, @() shLowLevel.synthesisPoints(C, S, GM, R, ...
    la, lo, rr, Method = "fft"), 'shLowLevel:options:notAllowed');
verifyError(testCase, @() shLowLevel.synthesisPoints(C, S, GM, R, ...
    la, lo, rr, ClenshawFrom = 0), 'shLowLevel:options:badRange');
end

function testSynthesisPointsAutoIsClenshawByDefault(testCase)
%TESTSYNTHESISPOINTSAUTOISCLENSHAWBYDEFAULT v5.3.0: the SHIPPED default.
%   testSynthesisPointsAutoPicksTheFasterPath pins the rule while driving
%   ClenshawFrom by hand; this pins the number the toolbox actually
%   ships, because that is the thing a user gets and the thing that
%   changed. ClenshawFrom = 1 means "auto" is "clenshaw" for ANY point
%   count, including a single point.
%
%   Why 1 and not 150: benchPointsCrossover timed both paths on the same
%   points and "clenshaw" won at every count measured (P = 1..2000 at
%   nmax 60 and 120, P = 1..200 at nmax 360). 150 was the numpy
%   prototype's crossover and does not hold in
%   MATLAB, where "direct" is bounded by legendreALF and "clenshaw" never
%   calls it. No clock is involved here - dispatch is checked bitwise.
GM = 3.986004415e14; R = 6378136.3;
rng(52);
nmax = 10;
C = tril(randn(nmax+1)) * 1e-9; S = tril(randn(nmax+1), -1) * 1e-9;
for n = [1, 2, 17, 400]
    la = linspace(-70, 70, n)';
    lo = mod(7 * (1:n)', 360);
    rr = R + (1:n)' * 25;
    auto = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr);
    cle = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, ...
        Method = "clenshaw");
    verifyTrue(testCase, isequal(auto, cle), sprintf( ...
        'default auto must be the clenshaw path at P = %d', n));
end
% the default is 1, so nothing can fall below it: mustBePositive already
% forbids 0, which makes "auto is always clenshaw" a property of the
% shipped surface and not merely of the numbers chosen above
verifyError(testCase, @() shLowLevel.synthesisPoints(C, S, GM, R, ...
    la, lo, rr, ClenshawFrom = 0), 'shLowLevel:options:badRange');
% and direct is still reachable - the fast default must not have retired
% the bitwise path
dir = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr, ...
    Method = "direct");
verifyFalse(testCase, isequal(dir, cle), ...
    'direct and clenshaw returned identical bits: one path is not running');
% Deliberately NOT re-asserting how closely the two agree.
% testCorrectness/testSynthesisPointsMethodsAgree owns that property and
% bounds it the way the oracle defines it - max|clenshaw - direct| over
% max|direct|, across three degrees, three quantities, both Nmin values
% and near-pole latitudes. A per-element RelTol here is a DIFFERENT
% statistic: on a white-spectrum fixture the sum cancels to a near-zero
% value whose relative error is 6e-13 while the field-relative error is
% 6e-14, so such an assertion fails without anything being wrong. This
% test owns dispatch, which it checks bitwise.
end

function testRemoveGIASigmaContract(testCase)
%TESTREMOVEGIASIGMACONTRACT WP5 5c: the Sigma option's surface and its
%   one identifier. Sigma must match the GIA model in size - a mismatched
%   sigma field silently zero-padded would attach the wrong uncertainty
%   to the wrong degree, which is worse than refusing.
nmax = 3; n1 = nmax + 1; T = 4;
ep = 2008 + (0:T-1)'/12;
ts = shSeries(zeros(n1, n1, T), Ss = zeros(n1, n1, T), Epochs = ep);
gia = shCoefficients(tril(ones(n1)) * 1e-11, tril(ones(n1), -1) * 1e-11);
bad = shCoefficients(tril(ones(n1 + 2)) * 1e-12, ...
    tril(ones(n1 + 2), -1) * 1e-12);
verifyError(testCase, @() ts.removeGIA(gia, Sigma = bad), ...
    'shSeries:removeGIA:badSigma');
verifyError(testCase, @() ts.removeGIA(gia, Sigma = 42), ...
    'shSeries:removeGIA:badSigma');
% info is a documented struct: every field the help names must exist
sig = shCoefficients(tril(ones(n1)) * 4e-12, tril(ones(n1), -1) * 4e-12);
[~, info] = ts.removeGIA(gia, Sigma = sig);
for f = ["t0", "rateSigmaC", "rateSigmaS", "propagated", ...
        "sigmaWasEmpty", "correlated"]
    verifyTrue(testCase, isfield(info, f), ...
        sprintf('info lacks the documented field %s', f));
end
% an explicit Sigma OVERRIDES the model's own
gsig = shCoefficients(gia.C, gia.S, ...
    SigmaC = tril(ones(n1)) * 9e-12, SigmaS = tril(ones(n1), -1) * 9e-12);
[~, iOver] = ts.removeGIA(gsig, Sigma = sig);
verifyEqual(testCase, iOver.rateSigmaC, sig.C, 'AbsTol', 0);
[~, iOwn] = ts.removeGIA(gsig);
verifyEqual(testCase, iOwn.rateSigmaC, gsig.sigmaC, 'AbsTol', 0);
end

function testSynthesisOwnsItsOwnIdentifiers(testCase)
% shSynthesis raised bare shSynthesis:* until v4.0.0. badInput and badP
% had no test at all; badMethod is pinned above.
rng(4002);
L = 8;
C = tril(randn(L+1));  S = tril(randn(L+1), -1);
GM = 1;  R = 1;  lat = [-30 0 30];  lon = 0:90:270;
verifyError(testCase, ...
    @() shLowLevel.shSynthesis(C, S(:, 1:end-1), GM, R, lat, lon), ...
    'shLowLevel:shSynthesis:badInput');
verifyError(testCase, ...
    @() shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Nmax = L + 5), ...
    'shLowLevel:shSynthesis:badInput');
% a P that does not match nmax/latVec is refused rather than used
verifyError(testCase, ...
    @() shLowLevel.shSynthesis(C, S, GM, R, lat, lon, P = zeros(2, 2, 1)), ...
    'shLowLevel:shSynthesis:badP');
end

function testLeakageDataDrivenIDs(testCase)
%TESTLEAKAGEDATADRIVENIDS WP5 5b: every identifier the function raises.
%   Seven guards, each pinned. tooFewEpochs and nanInput exist because
%   the phase and amplitude steps are regressions over the WHOLE series:
%   they cannot skip a gap, and below one annual cycle they fit noise.
%   Refusing is better than returning a confident number from four
%   months of data.
lat = linspace(-89, 89, 25);
lon = (0:25) * (360/26);
R = zeros(numel(lat), numel(lon)); R(10:14, 5:9) = 1;
good = repmat(R, 1, 1, 12) .* reshape(1:12, 1, 1, []) * 0.01;
verifyError(testCase, @() shLowLevel.leakageDataDriven(good(:,:,1:4), ...
    lat, lon, Mask = R), "shLowLevel:leakageDataDriven:tooFewEpochs");
bad = good; bad(3, 3, 2) = NaN;
verifyError(testCase, @() shLowLevel.leakageDataDriven(bad, lat, lon, ...
    Mask = R), "shLowLevel:leakageDataDriven:nanInput");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good, lat, lon), ...
    "shLowLevel:leakageDataDriven:badMask");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good, lat, lon, ...
    Mask = R(1:3, 1:3)), "shLowLevel:leakageDataDriven:badMask");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good, lat, lon, ...
    Mask = zeros(size(R))), "shLowLevel:leakageDataDriven:emptyMask");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good(1:3,:,:), ...
    lat, lon, Mask = R), "shLowLevel:leakageDataDriven:badSize");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good, lat, lon, ...
    Mask = R, Filter = "wavelet"), ...
    "shLowLevel:leakageDataDriven:badFilter");
verifyError(testCase, @() shLowLevel.leakageDataDriven(good, lat, lon, ...
    Mask = R, Filter = "gaussnope"), ...
    "shLowLevel:leakageDataDriven:badFilter");
% the grid must be sliced too, or badSize fires first and the badNmax
% guard is never reached - which is exactly what happened here
verifyError(testCase, @() shLowLevel.leakageDataDriven(good(1:3,:,:), ...
    lat(1:3), lon, Mask = R(1:3,:), Nmax = 1), ...
    "shLowLevel:leakageDataDriven:badNmax");
end

function testLeakageDataDrivenInfoFields(testCase)
%TESTLEAKAGEDATADRIVENINFOFIELDS Every field the help documents must
%   exist and have the documented shape. help_audit checks the two
%   agree statically; this checks the code actually builds them.
lat = linspace(-89, 89, 33);
lon = (0:33) * (360/34);
[LO, LA] = meshgrid(lon, lat);
R = double(sind(LA)*sind(0) + cosd(LA)*cosd(0).*cosd(LO - 40) >= cosd(20));
T = 24; t = (0:T-1)'/12;
g = zeros(numel(lat), numel(lon), T);
for k = 1:T
    g(:,:,k) = (0.1*sin(2*pi*t(k)) + 0.02*t(k)) * R;
end
[fHat, info] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = R);
verifyEqual(testCase, size(fHat), [T 1]);
for f = ["filtered", "leakage", "deviation", "leakageOnce", ...
        "leakageTwice", "deviationOnce", "deviationTwice"]
    verifyTrue(testCase, isfield(info, f), ...
        sprintf("info lacks the documented field %s", f));
    verifyEqual(testCase, size(info.(f)), [T 1], ...
        sprintf("info.%s must be T x 1", f));
end
for f = ["phaseDeg", "leakageRatio", "deviationRatio", ...
        "areaFraction", "nmax", "filter"]
    verifyTrue(testCase, isfield(info, f), ...
        sprintf("info lacks the documented field %s", f));
    verifyEqual(testCase, numel(info.(f)), 1, ...
        sprintf("info.%s must be scalar", f));
end
verifyClass(testCase, info.filter, "string");
verifyEqual(testCase, info.filter, "gauss300");   % the documented default
verifyGreaterThan(testCase, info.areaFraction, 0);
verifyLessThan(testCase, info.areaFraction, 1);
end

function [C, S, GM, R] = wp3Coefficients()
%WP3COEFFICIENTS The deterministic set tests/oracles/validate_ellipsoid.py pins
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

function testEllipsoidWithZeroFlatteningIsTheSphere(testCase)
%TESTELLIPSOIDWITHZEROFLATTENINGISTHESPHERE WP3 metamorphic: the ellipsoid
%   path must DEGENERATE to the sphere, not approximate it. With f = 0 and
%   a = R, r(phi) is R exactly, (R/r)^p_n is 1 exactly and x*1 is exact, so
%   at Height 0 the two paths agree bitwise - synthesis, banded synthesis
%   and gradient alike. With Height > 0 the product is associated
%   differently ((f q) C against q (f C)), so there it is round-off.
[C, S, GM, R] = wp3Coefficients();
lat = -90:6:90;
lon = 0:10:350;
for q = ["potential", "gravity_disturbance", "gravity_anomaly", "gravity_gradient_rr"]
    s = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = q);
    e = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = q, ...
        Surface = "ellipsoid", Flattening = 0, SemiMajorAxis = R);
    verifyTrue(testCase, isequal(s, e), ...
        sprintf('%s: ellipsoid(f=0, a=R) is not the sphere', q));
end
sb = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = "potential", ...
    MaxMemGB = 1e-5);
eb = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = "potential", ...
    Surface = "ellipsoid", Flattening = 0, SemiMajorAxis = R, MaxMemGB = 1e-5);
verifyTrue(testCase, isequal(sb, eb), 'banded: ellipsoid(f=0, a=R) is not the sphere');
gs = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Quantity = "potential");
ge = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Quantity = "potential", ...
    Surface = "ellipsoid", Flattening = 0, SemiMajorAxis = R);
% isequaln: east is NaN at the poles on both paths, and must stay so
verifyTrue(testCase, isequaln(gs, ge), 'gradient: ellipsoid(f=0, a=R) is not the sphere');
sh = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, ...
    Quantity = "gravity_disturbance", Height = 2500);
eh = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, ...
    Quantity = "gravity_disturbance", Surface = "ellipsoid", ...
    Flattening = 0, SemiMajorAxis = R, Height = 2500);
verifyLessThan(testCase, max(abs(sh(:) - eh(:))) / max(abs(sh(:))), 1e-14);
end

function testEllipsoidSurfaceIDs(testCase)
%TESTELLIPSOIDSURFACEIDS The refusal is scoped and it says why. A quantity
%   with no radial law cannot be moved off the sphere; the geoid's message
%   names gamma(phi), because "half a correction" is the reason it is
%   refused and a bare identifier would not carry that.
[C, S, GM, R] = wp3Coefficients();
kn = zeros(41, 1);
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, 0:10:20, 0:10:20, ...
    Quantity = "geoid", Surface = "ellipsoid"), 'shLowLevel:shSynthesis:noRadialLaw');
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, 0:10:20, 0:10:20, ...
    Quantity = "ewh", kn = kn, Surface = "ellipsoid"), ...
    'shLowLevel:shSynthesis:noRadialLaw');
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, 0:10:20, ...
    0:10:20, Quantity = "geoid", Surface = "ellipsoid"), ...
    'shLowLevel:shSynthesisGradient:noRadialLaw');
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, 0, 0, ...
    Surface = "oblate"), 'shLowLevel:options:notAllowed');
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, 0, 0, ...
    Quantity = "potential", Surface = "ellipsoid", Height = -5), ...
    'MATLAB:validators:mustBeNonnegative');
try
    shLowLevel.shSynthesis(C, S, GM, R, 0, 0, Quantity = "geoid", Surface = "ellipsoid");
    verifyFail(testCase, 'the geoid on the ellipsoid did not error');
catch err
    verifySubstring(testCase, err.message, 'gamma(phi)');
end
% the surface quantities still work on the sphere - the refusal is scoped
verifyTrue(testCase, all(isfinite(shLowLevel.shSynthesis(C, S, GM, R, ...
    0:10:20, 0:10:20, Quantity = "geoid")), 'all'));
end

function testEllipsoidGradientInfo(testCase)
%TESTELLIPSOIDGRADIENTINFO info.r is one radius on the sphere and one per
%   latitude (grid) or per point (points) on the ellipsoid; info.surface
%   says which, so the number travels with its meaning.
[C, S, GM, R] = wp3Coefficients();
lat = [-60 0 30 75];
lon = 0:45:315;
[~, is] = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Quantity = "potential");
[~, ie] = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, ...
    Quantity = "potential", Surface = "ellipsoid", Height = 300);
verifyEqual(testCase, is.surface, "sphere");
verifyEqual(testCase, ie.surface, "ellipsoid");
verifyEqual(testCase, is.r, R);
verifyEqual(testCase, ie.r, shLowLevel.ellipsoidRadius(lat) + 300);
[~, ip] = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, [5 6 7 8], ...
    Quantity = "potential", Surface = "ellipsoid", Mode = "points");
verifyEqual(testCase, ip.r, shLowLevel.ellipsoidRadius(lat));
end

function testClassSurfaceForwarding(testCase)
%TESTCLASSSURFACEFORWARDING g.synthesis and g.gradient forward Surface,
%   SemiMajorAxis and the one Flattening the class already had - the same
%   ellipsoid for the latitude conversion and for the evaluation surface.
%   UseCache = false so both sides compute the Legendre functions the same
%   way and the comparison can be bitwise.
[C, S] = wp3Coefficients();
g = shCoefficients(C, S);
lat = -80:20:80;
lon = 0:40:320;
a = g.synthesis(lat, lon, Quantity = "gravity_disturbance", ...
    Surface = "ellipsoid", UseCache = false);
b = shLowLevel.shSynthesis(g.C, g.S, g.GM, g.R, lat, lon, ...
    Quantity = 'gravity_disturbance', Surface = "ellipsoid");
verifyTrue(testCase, isequal(a, b), 'g.synthesis did not forward Surface');
a2 = g.synthesis(lat, lon, Quantity = "gravity_disturbance", ...
    Surface = "ellipsoid", Flattening = 1/300, SemiMajorAxis = 6378000, ...
    UseCache = false);
b2 = shLowLevel.shSynthesis(g.C, g.S, g.GM, g.R, lat, lon, ...
    Quantity = 'gravity_disturbance', Surface = "ellipsoid", ...
    Flattening = 1/300, SemiMajorAxis = 6378000);
verifyTrue(testCase, isequal(a2, b2), 'g.synthesis did not forward the ellipsoid');
dg = g.gradient(lat, lon, Quantity = "potential", Surface = "ellipsoid");
dl = shLowLevel.shSynthesisGradient(g.C, g.S, g.GM, g.R, lat, lon, ...
    Quantity = "potential", Surface = "ellipsoid");
verifyTrue(testCase, isequaln(dg, dl), 'g.gradient did not forward Surface');
end

% ------------------------------------------- WP7: lanes behind the class
% Every WP7 method is a thin delegate. These pin each one BITWISE against
% the call it makes, with options and with none. The no-option call is the
% one that holds a method which declares no defaults to the lane's own.

function ts = wp7Series(nmax, T, seed)
%WP7SERIES Deterministic series for the WP7 delegation tests: random
%   coefficients whose degree amplitude falls as 1/(n+1)^2, formal sigmas
%   and monthly epochs. Raw-stack form, so the series carries no names.
rng(seed);
n1 = nmax + 1;
dec = 1 ./ ((0:nmax)' + 1) .^ 2;
Cs = zeros(n1, n1, T);
Ss = zeros(n1, n1, T);
for k = 1:T
    Cs(:, :, k) = tril(randn(n1) .* dec) * 1e-9;
    s = tril(randn(n1) .* dec) * 1e-9;
    s(:, 1) = 0;
    Ss(:, :, k) = s;
end
sig = repmat(tril(1e-11 * ones(n1)), 1, 1, T);
ts = shSeries(Cs, Ss = Ss, Epochs = 2005 + ((1:T)' - 0.5) / 12, ...
    SigmaCs = sig, SigmaSs = sig);
end

function testSeriesKalmanIsKalmanChain(testCase)
%TESTSERIESKALMANISKALMANCHAIN ts.kalman is shLowLevel.kalmanChain with the
%   series as the observations - bitwise, with options and with the lane's
%   defaults.
tsObs = wp7Series(3, 36, 71);
tsModel = wp7Series(3, 36, 72);
[a, ra] = tsObs.kalman(ModelSeries = tsModel, Order = 1, ...
    Climatology = false, Shrink = 1e-6);
[b, rb] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, Order = 1, ...
    Climatology = false, Shrink = 1e-6);
verifyTrue(testCase, isequaln(a, b), 'ts.kalman differs from kalmanChain');
verifyTrue(testCase, isequaln(ra, rb), 'the report differs from kalmanChain''s');
[a0, ra0] = tsObs.kalman(ModelSeries = tsModel);
[b0, rb0] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel);
verifyTrue(testCase, isequaln(a0, b0) && isequaln(ra0, rb0), ...
    'with the lane defaults, ts.kalman differs from kalmanChain');
end

function testFitClimatologyRoutes(testCase)
%TESTCLIMATOLOGYFITROUTES A34: ts.kalman and ts.regionalKalman forward
%   FitClimatology to their lanes bitwise, and both lanes refuse a value
%   outside "observations" | "filtered".
tsObs = wp7Series(3, 36, 74);
tsModel = wp7Series(3, 120, 75);
[a, ra] = tsObs.kalman(ModelSeries = tsModel, FitClimatology = "filtered");
[b, rb] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, FitClimatology = "filtered");
verifyTrue(testCase, isequaln(a, b) && isequaln(ra, rb), ...
    'ts.kalman does not forward FitClimatology');
B = tsObs.regionalBasis(@(la, lo) double(la > 50));
[a1, o1] = tsObs.regionalKalman(B, ModelSeries = tsModel, FitClimatology = "filtered");
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsModel, ...
    FitClimatology = "filtered");
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman does not forward FitClimatology');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    FitClimatology = "model"), 'shLowLevel:options:notAllowed');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsModel, ...
    FitClimatology = "model"), 'shLowLevel:options:notAllowed');
end

function testKalmanSecondSeriesRouteAndGuards(testCase)
%TESTKALMANSECONDSERIESROUTEANDGUARDS WP9 9a: ts.kalman forwards the
%   second-series options to shLowLevel.kalmanChain bitwise; without
%   SecondSeries the report carries no second-series fields; and each
%   guard of the second group raises its own identifier.
tsObs = wp7Series(3, 36, 76);
tsSec = wp7Series(3, 36, 77);
tsModel = wp7Series(3, 120, 78);
[a, ra] = tsObs.kalman(ModelSeries = tsModel, SecondSeries = tsSec, ...
    SecondScale = false, MinOverlap = 12, SecondTolerance = 0.02);
[b, rb] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsSec, SecondScale = false, MinOverlap = 12, ...
    SecondTolerance = 0.02);
verifyTrue(testCase, isequaln(a, b) && isequaln(ra, rb), ...
    'ts.kalman does not forward the second-series options');
verifyTrue(testCase, all(ra.observedBy == "both"));
[~, r0] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel);
verifyFalse(testCase, isfield(r0, 'second') || isfield(r0, 'observedBy'), ...
    'a chain without SecondSeries reports second-series fields');
verifyError(testCase, @() shLowLevel.kalmanChain(string(tempname), ...
    ModelSeries = tsModel, SecondSeries = tsSec), ...
    'shLowLevel:kalmanChain:secondInNeqMode');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = wp7Series(4, 36, 77)), 'shLowLevel:kalmanChain:secondMismatch');
bad = tsSec.Cs;
bad(3, 1, 5) = NaN;
tsNaN = shSeries(bad, Ss = tsSec.Ss, Epochs = tsSec.epochs);
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsNaN), 'shLowLevel:kalmanChain:secondNotFinite');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsSec, MinOverlap = 37), 'shLowLevel:kalmanChain:noOverlap');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsSec, SecondSigma = [1 2 3]), ...
    'shLowLevel:kalmanChain:badSecondNoise');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsSec, SecondSigma = "formal"), ...
    'shLowLevel:kalmanChain:badSecondNoise');
[~, rg] = shLowLevel.kalmanChain(tsObs, ModelSeries = tsModel, ...
    SecondSeries = tsSec, SecondSigma = 1e-11 * ones(4, 1));
verifyEqual(testCase, rg.second.sigma, [0; 0; 1e-11; 1e-11], ...
    'a given SecondSigma is used as given, 0 where the index holds no degree');
end

function testNeqClimatologyGuards(testCase)
%TESTNEQCLIMATOLOGYGUARDS WP9 9b: each guard of shLowLevel.neqClimatology
%   on records raises its own identifier.
idx = shLowLevel.shIndex(2);
P = idx.P;
recs = struct('N', {}, 'b', {}, 'epoch', {});
for k = 1:8
    recs(k) = struct('N', eye(P), 'b', ones(P, 1), 'epoch', 2005 + k / 12);
end
verifyError(testCase, @() shLowLevel.neqClimatology(recs), ...
    'shLowLevel:neqClimatology:noNmax');
bad = recs;
bad(2).N = eye(P + 1);
verifyError(testCase, @() shLowLevel.neqClimatology(bad, Nmax = 2), ...
    'shLowLevel:neqClimatology:badRecord');
verifyError(testCase, @() shLowLevel.neqClimatology(recs, Nmax = 2, ...
    DeviationCov = ones(P + 1, 1)), 'shLowLevel:neqClimatology:badDeviationCov');
verifyError(testCase, @() shLowLevel.neqClimatology(recs(1:3), Nmax = 2), ...
    'shLowLevel:neqClimatology:singular');
verifyError(testCase, @() shLowLevel.neqClimatology(recs, Nmax = 2, ...
    MaxMemGB = 1e-9), 'shLowLevel:neqClimatology:tooLarge');
[clim, info] = shLowLevel.neqClimatology(recs, Nmax = 2);
verifyEqual(testCase, clim.nmax, 2);
verifyEqual(testCase, info.P, P);
end

function testSeriesEofIsEofAnalysis(testCase)
%TESTSERIESEOFISEOFANALYSIS ts.eof is shLowLevel.eofAnalysis(ts), bitwise.
ts = wp7Series(6, 20, 73);
[m1, p1, v1, i1] = ts.eof(NModes = 3, Center = false);
[m2, p2, v2, i2] = shLowLevel.eofAnalysis(ts, NModes = 3, Center = false);
verifyTrue(testCase, isequaln({m1, p1, v1, i1}, {m2, p2, v2, i2}), ...
    'ts.eof differs from eofAnalysis');
[m1, p1, v1, i1] = ts.eof();
[m2, p2, v2, i2] = shLowLevel.eofAnalysis(ts);
verifyTrue(testCase, isequaln({m1, p1, v1, i1}, {m2, p2, v2, i2}), ...
    'with the lane defaults, ts.eof differs from eofAnalysis');
end

function testSeriesWriteIsCoefficientsWrite(testCase)
%TESTSERIESWRITEISCOEFFICIENTSWRITE ts.write writes, per epoch, the file
%   g.write writes for ts.at(k) - identical except the "# written by" line,
%   which carries the minute of writing - leaves no sidecar by default, and
%   a folder written with epoch-bearing names reads back as the series.
names = ["GSM-2_2005001-2005031_WP7.gfc"; "GSM-2_2005032-2005059_WP7.gfc"; ...
    "GSM-2_2005060-2005090_WP7.gfc"];
ep = zeros(3, 1);
for k = 1:3
    meta = shLowLevel.parseGraceFilename(names(k));
    ep(k) = meta.epoch;
end
src = wp7Series(5, 3, 74);
ts = shSeries(src.Cs, Ss = src.Ss, Epochs = ep, SigmaCs = src.sigmaCs, ...
    SigmaSs = src.sigmaSs, ProductType = "GSM");
d1 = tempname; mkdir(d1); c1 = onCleanup(@() rmIfFolder(d1));
d2 = tempname; mkdir(d2); c2 = onCleanup(@() rmIfFolder(d2));
ts.write(d1, FileNames = names);
keep = @(x) x(~startsWith(x, "# written by"));
for k = 1:3
    g = ts.at(k);
    g.write(fullfile(d2, names(k)), Sidecar = false);
    a = splitlines(string(fileread(fullfile(d1, names(k)))));
    b = splitlines(string(fileread(fullfile(d2, names(k)))));
    verifyEqual(testCase, keep(a), keep(b), ...
        sprintf('file %d is not what g.write writes', k));
end
verifyEmpty(testCase, dir(fullfile(d1, '*.json')), ...
    'ts.write must not leave provenance sidecars by default');
back = shSeries.fromFolder(d1);
verifyEqual(testCase, back.epochs, ts.epochs, ...
    'the epochs did not come back from the file names');
% %22.14e keeps 15 significant digits, so the round trip is bounded by that
% print precision - the same bound as testWriteReadRoundtrip
verifyEqual(testCase, back.Cs, ts.Cs, 'RelTol', 1e-13, 'AbsTol', 1e-18);
verifyEqual(testCase, back.Ss, ts.Ss, 'RelTol', 1e-13, 'AbsTol', 1e-18);
end

function testSeriesWriteGuardsItsNames(testCase)
%TESTSERIESWRITEGUARDSITSNAMES ts.write refuses a missing folder and names
%   that are not one-per-epoch, and warns when a name would lose its epoch.
ts = wp7Series(3, 2, 75);
d = tempname; mkdir(d); c = onCleanup(@() rmIfFolder(d));
verifyError(testCase, @() ts.write(fullfile(d, 'nope')), ...
    'shSeries:write:noFolder');
verifyError(testCase, @() ts.write(d), 'shSeries:write:badFileNames');
verifyError(testCase, @() ts.write(d, FileNames = ["a.gfc"; "a.gfc"]), ...
    'shSeries:write:badFileNames');
verifyWarning(testCase, @() ts.write(d, FileNames = ["a.gfc"; "b.gfc"]), ...
    'shSeries:write:epochNotInName');
end

function testWriteStatesTheTideSystem(testCase)
%TESTWRITESTATESTHETIDESYSTEM v6.5.0: ts.write and g.write take
%   TideSystem. Omitted, a series' files say "unknown" as before (this
%   raw-stack series states none, v10.0.0); given, the header states it and shCoefficients.read
%   brings it back. The two files differ in the tide_system line only (and
%   the "# written by" minute). A field that states its own system refuses
%   another (a label is not a conversion), and accepts its own.
%   Oracle: the reader's tideSystem of the written file; no tolerance.
src = wp7Series(4, 1, 76);
ts = shSeries(src.Cs, Ss = src.Ss, Epochs = NaN);   % no epoch: no name check
d = tempname; mkdir(d); c = onCleanup(@() rmIfFolder(d));
ts.write(d, FileNames = "plain_2005-01.gfc");
ts.write(d, FileNames = "stated_2005-01.gfc", TideSystem = "zero_tide");
a = shCoefficients.read(fullfile(d, "plain_2005-01.gfc"));
b = shCoefficients.read(fullfile(d, "stated_2005-01.gfc"));
verifyEqual(testCase, a.tideSystem, "unknown", 'omitted: still unknown');
verifyEqual(testCase, b.tideSystem, "zero_tide", 'given: not stated in the header');
keep = @(x) x(~startsWith(x, "# written by") & ~startsWith(x, "tide_system"));
fa = splitlines(string(fileread(fullfile(d, "plain_2005-01.gfc"))));
fb = splitlines(string(fileread(fullfile(d, "stated_2005-01.gfc"))));
verifyEqual(testCase, keep(fa), keep(fb), 'the files differ beyond the tide line');
verifyEqual(testCase, b.C, a.C, 'the coefficients changed');
g = shCoefficients(a.C, a.S, TideSystem = "tide_free");
verifyError(testCase, @() g.write(fullfile(d, "x.gfc"), TideSystem = "zero_tide", ...
    Sidecar = false), 'shCoefficients:write:tideSystemConflict');
g.write(fullfile(d, "y.gfc"), TideSystem = "tide_free", Sidecar = false);
verifyEqual(testCase, shCoefficients.read(fullfile(d, "y.gfc")).tideSystem, "tide_free");
verifyError(testCase, @() ts.write(d, FileNames = "z_2005-01.gfc", TideSystem = "zero"), ...
    'shLowLevel:options:notAllowed');
end

function testSeriesGradientStacksEpochs(testCase)
%TESTSERIESGRADIENTSTACKSEPOCHS page k of ts.gradient is g.gradient of
%   epoch k, on a grid and at points; INFO is the first epoch's.
ts = wp7Series(8, 3, 76);
lat = -60:30:60;
lon = 0:45:315;
[dq, info] = ts.gradient(lat, lon, Quantity = "potential");
[dp, ~] = ts.gradient([10 20 30], [5 15 25], Quantity = "geoid", ...
    Mode = "points");
for k = 1:3
    g = ts.at(k);
    [d, ik] = g.gradient(lat, lon, Quantity = "potential");
    verifyTrue(testCase, isequal(dq.north(:, :, k), d.north) && ...
        isequal(dq.east(:, :, k), d.east) && isequal(dq.up(:, :, k), d.up), ...
        sprintf('page %d is not g.gradient of epoch %d', k, k));
    if k == 1
        verifyTrue(testCase, isequaln(info, ik), 'INFO is not the first epoch''s');
    end
    e = g.gradient([10 20 30], [5 15 25], Quantity = "geoid", Mode = "points");
    verifyTrue(testCase, isequal(dp.north(:, :, k), e.north) && ...
        isequal(dp.east(:, :, k), e.east), ...
        sprintf('points: page %d is not epoch %d', k, k));
end
verifyEqual(testCase, size(dq.north), [numel(lat), numel(lon), 3]);
verifyEqual(testCase, size(dp.north), [3, 1, 3]);
verifyEmpty(testCase, dp.up, 'a surface quantity has no up component');
end

function testSeriesLeakageCorrectIsTheLane(testCase)
%TESTSERIESLEAKAGECORRECTISTHELANE ts.leakageCorrect is g.synthesis plus
%   shLowLevel.leakageCorrect per epoch, with the series' GM and R.
ws = warning('off', 'shLowLevel:leakageCorrect:unregularised');
cw = onCleanup(@() warning(ws));
ts = wp7Series(10, 2, 77);
lat = -85:10:85;
lon = 0:10:350;
kn = -0.3 * (1 - exp(-(0:10)' / 3));
[LO, LA] = meshgrid(lon, lat);
mask = cosd(LA) .* cosd(LO - 40) >= cosd(30);
[m, info] = ts.leakageCorrect(lat, lon, Filter = "gauss500", kn = kn, ...
    Mask = mask, MaxIter = 5, Quiet = true);
for k = 1:2
    g = ts.at(k);
    Z = g.synthesis(lat, lon, Quantity = "ewh", kn = kn);
    [mk, ik] = shLowLevel.leakageCorrect(Z, lat, lon, Filter = "gauss500", ...
        Mask = mask, MaxIter = 5, Quiet = true, GM = ts.GM, R = ts.R);
    verifyTrue(testCase, isequal(m(:, :, k), mk) && isequaln(info(k), ik), ...
        sprintf('epoch %d is not the lane''s answer', k));
end
verifyEqual(testCase, size(m), [numel(lat), numel(lon), 2]);
end

function testSeriesLeakageDataDrivenIsTheLane(testCase)
%TESTSERIESLEAKAGEDATADRIVENISTHELANE ts.leakageDataDriven is the stack of
%   g.synthesis fields through shLowLevel.leakageDataDriven, with the
%   series' GM and R.
ts = wp7Series(8, 12, 78);
lat = linspace(-87, 87, 30);
lon = (0:35) * 10;
kn = -0.3 * (1 - exp(-(0:8)' / 3));
[LO, LA] = meshgrid(lon, lat);
basin = double(cosd(LA) .* cosd(LO - 40) >= cosd(25));
[f, info] = ts.leakageDataDriven(lat, lon, Mask = basin, ...
    Filter = "gauss300", kn = kn);
stack = zeros(numel(lat), numel(lon), 12);
for k = 1:12
    g = ts.at(k);
    stack(:, :, k) = g.synthesis(lat, lon, Quantity = "ewh", kn = kn);
end
[f2, info2] = shLowLevel.leakageDataDriven(stack, lat, lon, Mask = basin, ...
    Filter = "gauss300", GM = ts.GM, R = ts.R);
verifyTrue(testCase, isequal(f, f2) && isequaln(info, info2), ...
    'ts.leakageDataDriven is not the lane''s answer');
end

function testLeakageMethodsRequireAFilter(testCase)
%TESTLEAKAGEMETHODSREQUIREAFILTER a series cannot know which filter its data
%   saw, so both leakage methods refuse to guess - unlike the functions,
%   which default to gauss300.
ts = wp7Series(4, 12, 79);
lat = -80:20:80;
lon = 0:30:330;
verifyError(testCase, @() ts.leakageCorrect(lat, lon, kn = zeros(5, 1)), ...
    'shSeries:leakageCorrect:noFilter');
verifyError(testCase, @() ts.leakageDataDriven(lat, lon, kn = zeros(5, 1), ...
    Mask = ones(numel(lat), numel(lon))), ...
    'shSeries:leakageDataDriven:noFilter');
end

function testCoefficientsBasinAverageIsTheSeriesMethod(testCase)
%TESTCOEFFICIENTSBASINAVERAGEISTHESERIESMETHOD g.basinAverage is the
%   one-epoch shSeries.basinAverage, bitwise, and inherits its size check.
ts = wp7Series(4, 1, 80);
g = ts.at(1);
idx = shLowLevel.shIndex(4);
rng(81);
B = randn(idx.P, 3);
verifyTrue(testCase, isequal(g.basinAverage(B), ts.basinAverage(B)), ...
    'g.basinAverage is not the one-epoch shSeries.basinAverage');
verifyEqual(testCase, size(g.basinAverage(B)), [3 1]);
verifyError(testCase, @() g.basinAverage(B(1:end-1, :)), ...
    'shSeries:basinAverage:badBasis');
end

function testCoefficientsErrorMapIsTheLane(testCase)
%TESTCOEFFICIENTSERRORMAPISTHELANE g.errorMap is shLowLevel.errorMap with
%   the object's GM and R: from its formal sigmas as a diagonal covariance
%   by default, from a full covariance unchanged when one is given.
ts = wp7Series(3, 1, 82);
g = ts.at(1);
lat = [-40 10 55];
lon = [30 200];
idx = shLowLevel.shIndex(3);
M0 = diag(shLowLevel.vecFromCS(g.sigmaC, g.sigmaS, idx) .^ 2);
verifyTrue(testCase, isequal(g.errorMap(lat, lon), ...
    shLowLevel.errorMap(M0, idx, lat, lon, GM = g.GM, R = g.R)), ...
    'the formal-sigma map is not the lane''s');
idx2 = shLowLevel.shIndex(3, Nmin = 2);
rng(83);
A = randn(idx2.P) * 1e-10;
M = A * A';
a = g.errorMap(lat, lon, Cov = M, Idx = idx2, ...
    Quantity = "gravity_anomaly");
b = shLowLevel.errorMap(M, idx2, lat, lon, Quantity = "gravity_anomaly", ...
    GM = g.GM, R = g.R);
verifyTrue(testCase, isequal(a, b), 'a full covariance is not passed through');
bare = shCoefficients(g.C, g.S);
verifyError(testCase, @() bare.errorMap(lat, lon), ...
    'shCoefficients:errorMap:noCovariance');
end

function testToGridForwardsSurface(testCase)
%TESTTOGRIDFORWARDSSURFACE g.toGrid and ts.toGrid forward Surface and
%   SemiMajorAxis to g.synthesis, so their grids are the ones g.synthesis
%   returns. g.map forwards the same two options to g.toGrid; it needs
%   geoMap to run, so it is covered by the forwarding, not here.
ts = wp7Series(6, 2, 84);
g = ts.at(2);
lat = -80:20:80;
lon = 0:40:320;
b = g.toGrid(lat, lon, Quantity = "gravity_disturbance", ...
    Surface = "ellipsoid", SemiMajorAxis = 6378000, LatType = "geocentric");
z = g.synthesis(lat, lon, Quantity = "gravity_disturbance", ...
    Surface = "ellipsoid", SemiMajorAxis = 6378000);
verifyTrue(testCase, isequal(b.Z, z), 'g.toGrid did not forward Surface');
s = g.toGrid(lat, lon, Quantity = "gravity_disturbance", LatType = "geocentric");
verifyFalse(testCase, isequal(s.Z, b.Z), 'Surface = "ellipsoid" changed nothing');
bs = ts.toGrid(lat, lon, Quantity = "gravity_disturbance", ...
    Surface = "ellipsoid", SemiMajorAxis = 6378000, LatType = "geocentric");
verifyTrue(testCase, isequal(bs.Z(:, :, 2), z), 'ts.toGrid did not forward Surface');
end

% ------------------------------------------ A25: one filter-spec parser
function testFilterSpecReadsTheVocabulary(testCase)
%TESTFILTERSPECREADSTHEVOCABULARY each accepted form, and what it means.
s = shLowLevel.filterSpec("none");
verifyEqual(testCase, [s.kind, s.name], ["none", "none"]);
s = shLowLevel.filterSpec("gauss300");
verifyEqual(testCase, s.kind, "gauss");
verifyEqual(testCase, s.radiusKm, 300);
s = shLowLevel.filterSpec('gauss250');
verifyEqual(testCase, [s.kind, s.name], ["gauss", "gauss250"]);
verifyEqual(testCase, s.radiusKm, 250);
s = shLowLevel.filterSpec("DDK3");
verifyEqual(testCase, s.kind, "ddk");
verifyEqual(testCase, s.ddk, 3);
verifyTrue(testCase, isnan(s.radiusKm));
W = struct('blocks', {{}}, 'nmax', 10, 'name', "myW");
s = shLowLevel.filterSpec(W);
verifyEqual(testCase, [s.kind, s.name], ["W", "myW"]);
verifyTrue(testCase, isequal(s.W, W), 'a W struct must pass through unchanged');
s = shLowLevel.filterSpec(rmfield(W, 'name'));
verifyEqual(testCase, s.name, "custom W");
end

function testFilterSpecRefusesMalformedSpecs(testCase)
%TESTFILTERSPECREFUSESMALFORMEDSPECS the spellings that one lane or another
%   used to accept silently - a radius that is not a number, zero or
%   negative, a DDK outside 1..8, a file name that happens to start with
%   "DDK" - and the ones every lane refused. With two outputs the reason
%   comes back; with one it is an error.
bad = {"gauss", "gauss0", "gauss-5", "gaussX", "DDK0", "DDK9", "DDK3.mat", ...
    "ddk3", "Gauss300", "", "bogus", 3, {"none"}, ["none", "gauss300"]};
for i = 1:numel(bad)
    [s, msg] = shLowLevel.filterSpec(bad{i});
    verifyEqual(testCase, s.kind, "", sprintf('spec %d was accepted', i));
    verifyNotEqual(testCase, msg, "", sprintf('spec %d carries no reason', i));
    verifyError(testCase, @() shLowLevel.filterSpec(bad{i}), ...
        'shLowLevel:filterSpec:badSpec');
end
end

function testFilterSpecAllowedSubset(testCase)
%TESTFILTERSPECALLOWEDSUBSET a caller admits a subset - the GravIS grid
%   chains take only "none" and "gauss".
[s, msg] = shLowLevel.filterSpec("DDK3", Allowed = ["none", "gauss"]);
verifyEqual(testCase, s.kind, "");
verifyTrue(testCase, contains(msg, "ddk"), 'the reason must name the kind');
s = shLowLevel.filterSpec("gauss445", Allowed = ["none", "gauss"]);
verifyEqual(testCase, s.radiusKm, 445);
verifyError(testCase, @() shLowLevel.filterSpec(struct('name', "w"), ...
    Allowed = ["none", "gauss"]), 'shLowLevel:filterSpec:badSpec');
end

function testLanesRefuseAMalformedFilterFirst(testCase)
%TESTLANESREFUSEAMALFORMEDFILTERFIRST every lane refuses a malformed spec
%   under its OWN identifier, and the chains do it before they touch their
%   data: the folders below do not exist, so any other order would fail
%   with a different identifier. oceanChain and obpChain used to read any
%   text as a Gaussian radius, and the grid chains never checked one.
nf = string(tempname);
verifyError(testCase, @() shLowLevel.oceanChain(nf, Filter = "DDK3"), ...
    'shLowLevel:oceanChain:badFilter');
verifyError(testCase, @() shLowLevel.obpChain(nf, Filter = "gauss-1"), ...
    'shLowLevel:obpChain:badFilter');
verifyError(testCase, @() shLowLevel.greenlandChain(nf, nf, Filter = "gaussX"), ...
    'shLowLevel:gravisRegionChain:badFilter');
verifyError(testCase, @() shLowLevel.antarcticaChain(nf, nf, Filter = "DDK3"), ...
    'shLowLevel:gravisRegionChain:badFilter');
verifyError(testCase, @() shLowLevel.twsChain(nf, nf, Filter = "DDK9"), ...
    'shLowLevel:twsChain:badFilter');
verifyError(testCase, @() shLowLevel.standardChain(nf, Filter = "gauss0"), ...
    'shLowLevel:standardChain:badFilter');
lat = -80:20:80;
lon = 0:30:330;
verifyError(testCase, @() shLowLevel.gridScaling(ones(numel(lat), ...
    numel(lon), 2), lat, lon, Filter = "gauss"), 'shLowLevel:gridScaling:badFilter');
end

% ------------------------------------------- WP7 backlog: three more routes
function testCoefficientsSynthesisPointsIsTheLane(testCase)
%TESTCOEFFICIENTSSYNTHESISPOINTSISTHELANE g.synthesisPoints is
%   shLowLevel.synthesisPoints with the object's coefficients, GM and R.
ts = wp7Series(12, 1, 85);
g = ts.at(1);
lat = [-60; -10; 35; 80];
lon = [10; 100; 200; 300];
r = shLowLevel.ellipsoidRadius(lat) + [0; 1e3; 450e3; 5e3];
for q = ["potential", "gravity_disturbance", "gravity_anomaly"]
    a = g.synthesisPoints(lat, lon, r, Quantity = q, Nmin = 0);
    b = shLowLevel.synthesisPoints(g.C, g.S, g.GM, g.R, lat, lon, r, ...
        Quantity = q, Nmin = 0);
    verifyTrue(testCase, isequal(a, b), "g.synthesisPoints differs for " + q);
end
verifyTrue(testCase, isequal(g.synthesisPoints(lat, lon, r), ...
    shLowLevel.synthesisPoints(g.C, g.S, g.GM, g.R, lat, lon, r)), ...
    'with the lane defaults, g.synthesisPoints differs');
end

function testCoefficientsGradientTensorIsTheLane(testCase)
%TESTCOEFFICIENTSGRADIENTTENSORISTHELANE g.gradientTensor is
%   shLowLevel.shSynthesisGradientTensor with the object's C, S, GM and R.
ts = wp7Series(10, 1, 88);
g = ts.at(1);
lat = -60:30:60;
lon = 0:60:300;
[a, ia] = g.gradientTensor(lat, lon, Height = 3e5, Nmin = 3);
[b, ib] = shLowLevel.shSynthesisGradientTensor(g.C, g.S, g.GM, g.R, ...
    lat, lon, Height = 3e5, Nmin = 3);
verifyTrue(testCase, isequaln(a, b) && isequaln(ia, ib), ...
    'g.gradientTensor differs from the lane');
[a0, ia0] = g.gradientTensor(lat, lon);
[b0, ib0] = shLowLevel.shSynthesisGradientTensor(g.C, g.S, g.GM, g.R, lat, lon);
verifyTrue(testCase, isequaln(a0, b0) && isequaln(ia0, ib0), ...
    'with the lane defaults, g.gradientTensor differs');
end

function testCoefficientsVdkApplyIsTheLane(testCase)
%TESTCOEFFICIENTSVDKAPPLYISTHELANE the degrees inside Index are
%   shLowLevel.vdkApply's answer, the ones outside pass through, the
%   sigmas become NaN as for applyDDK, and the default Index is
%   shIndex(nmax, Nmin = 2).
ts = wp7Series(6, 1, 86);
g = ts.at(1);
idx = shLowLevel.shIndex(6, Nmin = 2);
rng(87);
A = randn(idx.P);
N = (A * A' + idx.P * eye(idx.P)) * 1e20;
sigM = [1e-10, -1.5];
[out, info] = g.vdkApply(N, sigM, Alpha = 0.5);
[xf, info2] = shLowLevel.vdkApply(shLowLevel.vecFromCS(g.C, g.S, idx), ...
    N, idx.n, sigM, Alpha = 0.5);
[cf, sf] = shLowLevel.csFromVec(xf, idx);
verifyTrue(testCase, isequal(out.C(3:end, :), cf(3:end, :)) && ...
    isequal(out.S(3:end, :), sf(3:end, :)), 'the filtered degrees are not the lane''s');
verifyTrue(testCase, isequal(out.C(1:2, :), g.C(1:2, :)) && ...
    isequal(out.S(1:2, :), g.S(1:2, :)), 'degrees outside Index must pass through');
verifyTrue(testCase, isequaln(info, info2), 'INFO is not the lane''s');
verifyTrue(testCase, all(isnan(out.sigmaC(:))) && all(isnan(out.sigmaS(:))), ...
    'the sigmas must become NaN, as for applyDDK');
verifyTrue(testCase, isequaln(g.vdkApply(N, sigM, Alpha = 0.5), ...
    g.vdkApply(N, sigM, Idx = idx, Alpha = 0.5)), ...
    'the default Idx is not shIndex(nmax, Nmin = 2)');
verifyError(testCase, @() g.vdkApply(N(1:end-1, 1:end-1), sigM), ...
    'shLowLevel:vdkApply:badSize');
end

% ------------------------------------------------- A28: the mask is required
function testOceanChainsRefuseAMissingMask(testCase)
%TESTOCEANCHAINSREFUSEAMISSINGMASK both ocean chains document OceanMask as
%   REQUIRED and defaulted it to [] without checking; oceanChain then failed
%   with MATLAB:badsubscript in its trend fit (A28). Both now refuse before
%   any data is read - the folder below does not exist.
nf = string(tempname);
kn = zeros(91, 1);
verifyError(testCase, @() shLowLevel.oceanChain(nf, kn = kn), ...
    'shLowLevel:oceanChain:noOcean');
verifyError(testCase, @() shLowLevel.obpChain(nf, kn = kn, GADFolder = nf), ...
    'shLowLevel:obpChain:noOcean');
end

% ------------------------------------------ WP5 5e: readGrid and analysis' Fill
function testReadGridContract(testCase)
%TESTREADGRIDCONTRACT every refusal of readGrid, each on a file built to
%   provoke it and nothing else.
verifyError(testCase, @() shLowLevel.readGrid([tempname, '.nc']), ...
    'shLowLevel:readGrid:fileNotFound');
d = tempname;
mkdir(d);
c = onCleanup(@() rmIfFolder(d));
nf = @(n) fullfile(d, n + ".nc");
% no coordinates at all
f = nf("nocoord");
nccreate(f, 'q', 'Dimensions', {'n', 3});
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:noCoordinates');
% a grid holding two fields, a time axis in months, a calendar without leap years
f = nf("two");
wgrid(f, 'days since 2002-01-01', "");
nccreate(f, 'b', 'Dimensions', {'lat', 3, 'lon', 4});
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:whichVar');
verifyError(testCase, @() shLowLevel.readGrid(f, Var = "nope"), 'shLowLevel:readGrid:noVar');
f = nf("months");
wgrid(f, 'months since 2002-01', "");
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:badTimeUnits');
f = nf("noleap");
wgrid(f, 'days since 2002-01-01', "noleap");
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:badCalendar');
% coordinates, but nothing on them
f = nf("nodata");
wcoords(f);
nccreate(f, 'q', 'Dimensions', {'n', 3});
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:noData');
% a third axis without a coordinate variable, and a fourth axis
f = nf("band");
wcoords(f);
nccreate(f, 'a', 'Dimensions', {'lat', 3, 'lon', 4, 'band', 2});
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:noTimeUnits');
f = nf("fourd");
wcoords(f);
nccreate(f, 'a', 'Dimensions', {'lat', 3, 'lon', 4, 'band', 2, 'time', 1});
verifyError(testCase, @() shLowLevel.readGrid(f), 'shLowLevel:readGrid:badDims');
end

function wcoords(f)
%WCOORDS lat (3) and lon (4) coordinates for the readGrid contract files.
nccreate(f, 'lat', 'Dimensions', {'lat', 3});
ncwrite(f, 'lat', [-30; 0; 30]);
ncwriteatt(f, 'lat', 'units', 'degrees_north');
nccreate(f, 'lon', 'Dimensions', {'lon', 4});
ncwrite(f, 'lon', [0; 90; 180; 270]);
ncwriteatt(f, 'lon', 'units', 'degrees_east');
end

function wgrid(f, timeUnits, calendar)
%WGRID a (lat, lon, time) field 'a' with the given time units and calendar.
wcoords(f);
nccreate(f, 'time', 'Dimensions', {'time', 2});
ncwrite(f, 'time', [0; 1]);
ncwriteatt(f, 'time', 'units', timeUnits);
if strlength(calendar) > 0
    ncwriteatt(f, 'time', 'calendar', char(calendar));
end
nccreate(f, 'a', 'Dimensions', {'lat', 3, 'lon', 4, 'time', 2});
end

function testAnalysisRefusesNaNUntilToldWhatTheyMean(testCase)
%TESTANALYSISREFUSESNANUNTILTOLDWHATTHEYMEAN a grid with NaN used to reach
%   every coefficient without an error. analysis now refuses it until Fill
%   says what the gaps mean - and with Fill it is exactly the analysis of
%   the filled grid, while Fill changes nothing on a grid without NaN.
lat = -85:10:85;
lon = 0:10:350;
[LO, LA] = meshgrid(lon, lat);
G = sind(LA) .* cosd(LO) + 0.1;
Gn = G;
Gn(LA > 60 & LO < 90) = NaN;
verifyError(testCase, @() shCoefficients.analysis(Gn, lat, lon, 8), ...
    'shCoefficients:analysis:nanInGrid');
a = shCoefficients.analysis(Gn, lat, lon, 8, Fill = 0);
Gz = Gn;
Gz(isnan(Gz)) = 0;
b = shCoefficients.analysis(Gz, lat, lon, 8);
verifyTrue(testCase, isequal(a.C, b.C) && isequal(a.S, b.S), ...
    'Fill = 0 is not the analysis of the zero-filled grid');
p = shCoefficients.analysis(G, lat, lon, 8, Fill = 5);
q = shCoefficients.analysis(G, lat, lon, 8);
verifyTrue(testCase, isequal(p.C, q.C) && isequal(p.S, q.S), ...
    'Fill changed a grid that holds no NaN');
end

% ------------------------------------------------ WP5: the method of scale
function testLeakageDataDrivenMethodContract(testCase)
%TESTLEAKAGEDATADRIVENMETHODCONTRACT the method of deviation stays the
%   default, bit for bit; the method used is reported; an unknown method is
%   refused; and ts.leakageDataDriven forwards Variant to the lane.
lat = linspace(-89, 89, 33);
lon = (0:33) * (360/34);
[LO, LA] = meshgrid(lon, lat);
mask = double(cosd(LA) .* cosd(LO - 40) >= cosd(20));
T = 24;
t = (0:T-1)' / 12;
g = zeros(numel(lat), numel(lon), T);
for k = 1:T
    g(:, :, k) = (0.1 * sin(2*pi*t(k)) + 0.02 * t(k)) * mask + ...
        0.03 * cos(2*pi*t(k) + 1) * (1 - mask) .* cosd(LA);
end
[a, ia] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = mask);
[b, ib] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = mask, ...
    Variant = "deviation");
verifyTrue(testCase, isequal(a, b) && isequaln(ia, ib), ...
    'the default is not the method of deviation');
verifyEqual(testCase, ia.method, "deviation");
verifyError(testCase, @() shLowLevel.leakageDataDriven(g, lat, lon, ...
    Mask = mask, Variant = "median"), 'shLowLevel:options:notAllowed');
ts = wp7Series(8, 12, 89);
kn = -0.3 * (1 - exp(-(0:8)' / 3));
lat2 = linspace(-87, 87, 30);
lon2 = (0:35) * 10;
[LO2, LA2] = meshgrid(lon2, lat2);
basin = double(cosd(LA2) .* cosd(LO2 - 40) >= cosd(25));
[f1, i1] = ts.leakageDataDriven(lat2, lon2, Mask = basin, ...
    Filter = "gauss300", kn = kn, Variant = "scale");
stack = zeros(numel(lat2), numel(lon2), 12);
for k = 1:12
    gk = ts.at(k);
    stack(:, :, k) = gk.synthesis(lat2, lon2, Quantity = "ewh", kn = kn);
end
[f2, i2] = shLowLevel.leakageDataDriven(stack, lat2, lon2, Mask = basin, ...
    Filter = "gauss300", Variant = "scale", GM = ts.GM, R = ts.R);
verifyTrue(testCase, isequal(f1, f2) && isequaln(i1, i2), ...
    'ts.leakageDataDriven did not forward Variant');
verifyEqual(testCase, i1.method, "scale");
end

% ------------------------------------------------ WP5 5a: Earth rotation
function testRotationExcitationContract(testCase)
%TESTROTATIONEXCITATIONCONTRACT the Earth's constants and the Love numbers
%   are required and checked, sizes and gaps are refused, and ts.excitation
%   is the lane on the series' C21 and S21, bitwise - with the axial term
%   only when a TN-14 table gives C20.
E = struct('M', 6.0e24, 'R', 6.4e6, 'C', 8.0e37, 'A', 7.97e37);
kn = [0; 0.027; -0.301];
c = [1; 2; 3] * 1e-10;
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, kn = kn, ...
    Earth = 42), 'shLowLevel:options:badType');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, kn = kn, ...
    Earth = "IERS1996"), 'shLowLevel:rotationExcitation:badEarth');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, kn = kn, ...
    Earth = rmfield(E, 'A')), 'shLowLevel:rotationExcitation:noEarth');
bad = E;
bad.A = E.C;
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, kn = kn, ...
    Earth = bad), 'shLowLevel:rotationExcitation:badEarth');
bad = E;
bad.M = -1;
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, kn = kn, ...
    Earth = bad), 'shLowLevel:rotationExcitation:badEarth');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, Earth = E), ...
    'shLowLevel:rotationExcitation:missingLoveNumbers');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, Earth = E, ...
    kn = [0; 0]), 'shLowLevel:rotationExcitation:knTooShort');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c(1:2), ...
    Earth = E, kn = kn), 'shLowLevel:rotationExcitation:badSize');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, ...
    C20 = c(1:2), Earth = E, kn = kn), 'shLowLevel:rotationExcitation:badSize');
verifyError(testCase, @() shLowLevel.rotationExcitation([c; NaN], ...
    [c; 0], Earth = E, kn = kn), 'shLowLevel:rotationExcitation:nanInput');
verifyError(testCase, @() shLowLevel.rotationExcitation(c, c, Earth = E, ...
    kn = kn, Reference = "median"), 'shLowLevel:options:notAllowed');

% the class method: the lane on the series' C21 and S21, no axial term
ts = wp7Series(4, 12, 91);
[tbl, info] = ts.excitation(Earth = E, kn = kn);
[pol, i2] = shLowLevel.rotationExcitation(squeeze(ts.Cs(3, 2, :)), ...
    squeeze(ts.Ss(3, 2, :)), Earth = E, kn = kn);
verifyTrue(testCase, isequal(tbl.chi1, pol.chi1) && ...
    isequal(tbl.chi2, pol.chi2) && isequaln(info, i2), ...
    'ts.excitation does not return the lane result');
verifyEqual(testCase, tbl.t, ts.epochs);
verifyFalse(testCase, ismember('chi3', tbl.Properties.VariableNames), ...
    'the axial term must be refused without a TN-14 C20');

% with a TN-14 table the axial term comes from the table C20
tn = struct('epochs', ts.epochs, ...
    'C20', -4.8416e-4 + 1e-10 * sin(ts.epochs), ...
    'sigmaC20', 1e-12 * ones(12, 1), 'C30', NaN(12, 1), ...
    'sigmaC30', NaN(12, 1));
[tbl2, info2] = ts.excitation(Earth = E, kn = kn, TN14 = tn, ...
    Reference = "none");
[ax, i3] = shLowLevel.rotationExcitation(squeeze(ts.Cs(3, 2, :)), ...
    squeeze(ts.Ss(3, 2, :)), C20 = tn.C20, Earth = E, kn = kn, ...
    Reference = "none");
verifyTrue(testCase, isequal(tbl2.chi3, ax.chi3) && ...
    isequal(tbl2.dLOD, ax.dLOD) && isequal(tbl2.chi1, ax.chi1) && ...
    isequaln(info2, i3), 'the axial term does not come from the TN-14 C20');
verifyEqual(testCase, tbl2.Properties.VariableUnits, ...
    {'yr', 'mas', 'mas', '1', 'ms'});
end

% ------------------------------------------------ WP5 5d: the gap series
function testBridgeGapsContract(testCase)
%TESTBRIDGEGAPSCONTRACT the refusals of shLowLevel.bridgeGaps, and
%   ts.bridgeGaps is the lane, bitwise, with options and with the lane's
%   default smoothing.
[ref, br] = bridgeCaseContract();
verifyError(testCase, @() shLowLevel.bridgeGaps(ref, br, MinOverlap = 7), ...
    'shLowLevel:bridgeGaps:noOverlap');
brGM = shSeries(br.Cs, Ss = br.Ss, Epochs = br.epochs, GM = 3.9860044e14);
verifyError(testCase, @() shLowLevel.bridgeGaps(ref, brGM, MinOverlap = 6), ...
    'shLowLevel:bridgeGaps:constantsMismatch');
bad = br.Cs;
bad(2, 1, 3) = NaN;
brNaN = shSeries(bad, Ss = br.Ss, Epochs = br.epochs);
verifyError(testCase, @() shLowLevel.bridgeGaps(ref, brNaN, MinOverlap = 6), ...
    'shLowLevel:bridgeGaps:nanInput');
[a, ia] = ref.bridgeGaps(br, RadiusKm = 0, MinOverlap = 6);
[b, ib] = shLowLevel.bridgeGaps(ref, br, RadiusKm = 0, MinOverlap = 6);
verifyTrue(testCase, isequaln(a.Cs, b.Cs) && isequaln(a.sigmaCs, b.sigmaCs) ...
    && isequal(a.names, b.names) && isequaln(ia, ib), ...
    'ts.bridgeGaps is not the lane, with options');
[a, ia] = ref.bridgeGaps(br, MinOverlap = 6);
[b, ib] = shLowLevel.bridgeGaps(ref, br, MinOverlap = 6);
verifyTrue(testCase, isequaln(a.Cs, b.Cs) && isequaln(ia, ib), ...
    'ts.bridgeGaps is not the lane, with the default smoothing');
verifyEqual(testCase, ia.radiusKm, 750);
end

function [ref, br] = bridgeCaseContract()
%BRIDGECASECONTRACT eight monthly fields at nmax 4; the reference lacks
%   months 4 and 7, the bridge has them all.
rng(95);
Cs = zeros(5, 5, 8);
Ss = Cs;
for t = 1:8
    Cs(:, :, t) = tril(randn(5)) * 1e-10;
    s = tril(randn(5)) * 1e-10;
    s(:, 1) = 0;
    Ss(:, :, t) = s;
end
ep = 2010 + ((1:8)' - 0.5) / 12;
keep = [1 2 3 5 6 8];
ref = shSeries(Cs(:, :, keep), Ss = Ss(:, :, keep), Epochs = ep(keep));
br = shSeries(0.9 * Cs + 1e-11 * tril(ones(5)), Ss = 0.9 * Ss, Epochs = ep);
end

% ------------------------------------------------ A30: NaN in the analysis
function testNaNNeverReachesAnAnalysis(testCase)
%TESTNANNEVERREACHESANANALYSIS A30. One NaN in a grid reaches every
%   coefficient of shAnalysisGrid, so the lane refuses it, in both of its
%   layouts; and the two lanes that fed it NaN refuse under their own
%   identifiers - leakageCorrect without a Mask (it reported 'diverged'),
%   gridScaling with a NaN model (it returned no finite k, silently).
%   leakageCorrect's tolerance of NaN outside both regions with a Mask
%   stays pinned in testLeakageCorrectRejectsNaNInsideMask.
lat = linspace(-89, 89, 33);
lon = (0:33) * (360 / 34);
[LO, LA] = meshgrid(lon, lat);
disc = cosd(LA) .* cosd(LO - 40) >= cosd(20);
field = 0.1 * disc + 0.02 * cosd(LA) .* sind(2 * LO);
bad = field;
bad(LA < -60) = NaN;
verifyError(testCase, @() shLowLevel.shAnalysisGrid(bad, lat, lon, 16), ...
    'shLowLevel:shAnalysisGrid:nanInGrid');
verifyError(testCase, @() shLowLevel.shAnalysisGrid(bad(:), LA(:), LO(:), 4, ...
    Method = "ls"), 'shLowLevel:shAnalysisGrid:nanInGrid');
res = cosd(LA) .* cosd(LO - 40) >= cosd(45);
verifyError(testCase, @() shLowLevel.leakageCorrect(bad, lat, lon, ...
    ResidualRegion = res, MaxIter = 5, NoiseLevel = 1e-3, Quiet = true), ...
    'shLowLevel:leakageCorrect:nanInput');
model = repmat(field, 1, 1, 12);
model(repmat(LA < -60, 1, 1, 12)) = NaN;
verifyError(testCase, @() shLowLevel.gridScaling(model, lat, lon, Quiet = true), ...
    'shLowLevel:gridScaling:nanInput');
end

% ------------------------------------------------ the class-surface backlog
function testCoefficientsBacklogRoutesAreTheirLanes(testCase)
%TESTCOEFFICIENTSBACKLOGROUTESARETHEIRLANES g.poleTideConvert and
%   g.slepianProject are their lanes, bitwise, with options and without.
ts = wp7Series(12, 2, 101);
g = ts.at(1);
a = g.poleTideConvert();
b = shLowLevel.poleTideConvert(g);
verifyTrue(testCase, isequal(a.C, b.C) && isequal(a.S, b.S), ...
    'g.poleTideConvert is not the lane with its defaults');
a = g.poleTideConvert(From = "IERS2018", To = "IERS2010", Mode = "solid");
b = shLowLevel.poleTideConvert(g, From = "IERS2018", To = "IERS2010", ...
    Mode = "solid");
verifyTrue(testCase, isequal(a.C, b.C) && isequal(a.S, b.S), ...
    'g.poleTideConvert is not the lane with options');
idx = shLowLevel.shIndex(12, Nmin = 0);
G = shLowLevel.slepianBasis(idx, @(la, lo) double(la > 60));
[a1, r1] = g.slepianProject(G, idx);
[a2, r2] = shLowLevel.slepianProject(g.C, g.S, G, idx);
verifyTrue(testCase, isequal(a1, a2) && isequal(r1, r2), ...
    'g.slepianProject is not the lane');
end

function testSeriesBacklogRoutesAreTheirLanes(testCase)
%TESTSERIESBACKLOGROUTESARETHEIRLANES ts.poleTideConvert is the lane's
%   raw form at every epoch, with names, sigmas and history kept;
%   ts.estimateDegree1, ts.combineCenters and ts.slepianProject are their
%   lanes, bitwise.
ts = wp7Series(12, 3, 102);
out = ts.poleTideConvert(From = "IERS2010", To = "IERS2018");
for k = 1:3
    [C2, S2] = shLowLevel.poleTideConvert(ts.Cs(:, :, k), ts.Ss(:, :, k), ...
        ts.epochs(k), From = "IERS2010", To = "IERS2018");
    verifyTrue(testCase, isequal(out.Cs(:, :, k), C2) && ...
        isequal(out.Ss(:, :, k), S2), sprintf('epoch %d is not the lane', k));
end
verifyEqual(testCase, out.sigmaCs, ts.sigmaCs);
verifyEqual(testCase, numel(out.history), numel(ts.history) + 1);
% estimateDegree1, on the grid and mask of
% testEstimateDegree1RecoversAKnownGeocentre
lat = -89:4:89;
lon = 0:4:356;
[LO, LA] = meshgrid(lon, lat);
kn = [0; 0.021; -0.3054; -0.1960; zeros(17, 1)];
ocean = ~(((LA > 10) & (LA < 70) & (LO > 250) & (LO < 350)) | ...
          ((LA > -40) & (LA < 30) & (LO > 10) & (LO < 60)));
t1 = wp7Series(12, 2, 103);
[d1, i1] = t1.estimateDegree1(ocean, kn = kn, LatDeg = lat, LonDeg = lon, ...
    Nmax = 12);
[d2, i2] = shLowLevel.estimateDegree1(t1, ocean, kn = kn, LatDeg = lat, ...
    LonDeg = lon, Nmax = 12);
verifyTrue(testCase, isequaln(d1, d2) && isequaln(i1, i2), ...
    'ts.estimateDegree1 is not the lane');
% combineCenters: three centres of 14 epochs, as testCombineCentersRecovery
tc = cell(1, 3);
for c = 1:3
    tc{c} = wp7Series(6, 14, 110 + c);
end
[m1, j1] = tc{1}.combineCenters(tc(2:3), MaxIter = 4);
[m2, j2] = shLowLevel.combineCenters(tc, MaxIter = 4);
verifyTrue(testCase, isequaln(m1.Cs, m2.Cs) && isequaln(m1.sigmaCs, ...
    m2.sigmaCs) && isequaln(j1, j2), 'ts.combineCenters is not the lane');
% slepianProject
idx = shLowLevel.shIndex(12, Nmin = 0);
G = shLowLevel.slepianBasis(idx, @(la, lo) double(la > 60));
[a1, r1] = ts.slepianProject(G, idx);
[a2, r2] = shLowLevel.slepianProject(ts.Cs, ts.Ss, G, idx);
verifyTrue(testCase, isequal(a1, a2) && isequal(r1, r2), ...
    'ts.slepianProject is not the lane');
end

function testCoefficientsLastBacklogRoutesAreTheirLanes(testCase)
%TESTCOEFFICIENTSLASTBACKLOGROUTESARETHEIRLANES g.basinKernel,
%   g.sensitivityKernel, g.designFilter and g.mcPropagate are their lanes,
%   bitwise, with options and without (v5.24.0). The kernels are built in
%   shIndex(nmax), the ordering g.basinAverage reads; designFilter reads
%   the object's sigmas, and none of them when Noise is given.
ts = wp7Series(12, 1, 121);
g = ts.at(1);
idx = shLowLevel.shIndex(12);
cap = @(la, lo) double(la > 50);
[b1, i1] = g.basinKernel(cap);
[b2, i2] = shLowLevel.basinKernel(idx, cap);
verifyTrue(testCase, isequaln(b1, b2) && isequaln(i1, i2), ...
    'g.basinKernel is not the lane with its defaults');
[b1, i1] = g.basinKernel(cap, BufferKm = 500, TaperKm = 300);
[b2, i2] = shLowLevel.basinKernel(idx, cap, BufferKm = 500, TaperKm = 300);
verifyTrue(testCase, isequaln(b1, b2) && isequaln(i1, i2), ...
    'g.basinKernel is not the lane with options');
verifyEqual(testCase, size(g.basinAverage(b1)), [1 1]);
[k1, j1] = g.sensitivityKernel(cap);
[k2, j2] = shLowLevel.sensitivityKernel(idx, cap);
verifyTrue(testCase, isequaln(k1, k2) && isequaln(j1, j2), ...
    'g.sensitivityKernel is not the lane with its defaults');
[k1, j1] = g.sensitivityKernel(cap, Alpha = 0.5, TaperKm = 300);
[k2, j2] = shLowLevel.sensitivityKernel(idx, cap, Alpha = 0.5, TaperKm = 300);
verifyTrue(testCase, isequaln(k1, k2) && isequaln(j1, j2), ...
    'g.sensitivityKernel is not the lane with options');
% designFilter: the formal sigmas, then a full covariance that replaces them
[W1, f1] = g.designFilter();
[W2, f2] = shLowLevel.designFilter(g.sigmaC, g.sigmaS);
verifyTrue(testCase, isequaln(W1, W2) && isequaln(f1, f2), ...
    'g.designFilter is not the lane with its defaults');
[W1, f1] = g.designFilter(Alpha = 0.5, Nmin = 3, Name = "mine");
[W2, f2] = shLowLevel.designFilter(g.sigmaC, g.sigmaS, Alpha = 0.5, ...
    Nmin = 3, Name = "mine");
verifyTrue(testCase, isequaln(W1, W2) && isequaln(f1, f2), ...
    'g.designFilter is not the lane with options');
rng(122);
A = randn(idx.P);
M = (A * A' + idx.P * eye(idx.P)) * 1e-22;
bare = shCoefficients(g.C, g.S);
[W1, f1] = bare.designFilter(Noise = M, Idx = idx);
[W2, f2] = shLowLevel.designFilter(g.sigmaC, g.sigmaS, Noise = M, Idx = idx);
verifyTrue(testCase, isequaln(W1, W2) && isequaln(f1, f2), ...
    'with Noise the sigmas must not matter, and a field without them must work');
verifyError(testCase, @() bare.designFilter(), ...
    'shLowLevel:designFilter:badSigma');
% mcPropagate: same seed, same draws
fun = @(gs) [gs.C(3, 1); gs.S(4, 2)];
o1 = g.mcPropagate(fun, N = 50, Seed = 123);
o2 = shLowLevel.mcPropagate(fun, g, N = 50, Seed = 123);
verifyTrue(testCase, isequaln(o1, o2), 'g.mcPropagate is not the lane');
o1 = g.mcPropagate(fun, N = 20, Seed = 124, KeepSamples = true);
o2 = shLowLevel.mcPropagate(fun, g, N = 20, Seed = 124, KeepSamples = true);
verifyTrue(testCase, isequaln(o1, o2), 'g.mcPropagate is not the lane with options');
end

function testSeriesLastBacklogRoutesAreTheirLanes(testCase)
%TESTSERIESLASTBACKLOGROUTESARETHEIRLANES ts.basinKernel,
%   ts.sensitivityKernel, ts.signalVarianceKaula, ts.basinScaling and
%   ts.buildCondFun are their lanes, bitwise (v5.24.0). buildCondFun takes
%   GM and R from the series - pinned on a series with a radius that is
%   not the lane's default.
ts = wp7Series(12, 24, 125);
idx = shLowLevel.shIndex(12);
cap = @(la, lo) double(la > 50);
[b1, i1] = ts.basinKernel(cap, OverSample = 3);
[b2, i2] = shLowLevel.basinKernel(idx, cap, OverSample = 3);
verifyTrue(testCase, isequaln(b1, b2) && isequaln(i1, i2), 'ts.basinKernel is not the lane');
verifyEqual(testCase, size(ts.basinAverage(b1)), [1 24]);
[k1, j1] = ts.sensitivityKernel(cap, Alpha = 2);
[k2, j2] = shLowLevel.sensitivityKernel(idx, cap, Alpha = 2);
verifyTrue(testCase, isequaln(k1, k2) && isequaln(j1, j2), ...
    'ts.sensitivityKernel is not the lane');
% signalVarianceKaula: the lane's default LRange [10, 60] exceeds nmax 12,
% so the bare call must meet the lane's refusal - the default is the lane's
[a1, s1] = ts.signalVarianceKaula(LRange = [3, 10]);
[a2, s2] = shLowLevel.signalVarianceKaula(ts.Cs, ts.Ss, ts.epochs, LRange = [3, 10]);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(s1, s2), ...
    'ts.signalVarianceKaula is not the lane');
verifyError(testCase, @() ts.signalVarianceKaula(), ...
    'shLowLevel:signalVarianceKaula:badRange');
% basinScaling: a Gaussian as a static operator in Nmin = 0 ordering, as in
% testBasinScalingRecoversFactor
idx0 = shLowLevel.shIndex(12, Nmin = 0);
Wn = shLowLevel.shGaussianWeights(12, 500);
W = diag(Wn(idx0.n + 1));
b0 = shLowLevel.basinKernel(idx0, cap);
ep = ts.epochs';
[q1, r1] = ts.basinScaling(W, b0, Idx = idx0, TYears = ep);
[q2, r2] = shLowLevel.basinScaling(W, b0, ts, Idx = idx0, TYears = ep);
verifyTrue(testCase, isequaln(q1, q2) && isequaln(r1, r2), 'ts.basinScaling is not the lane');
[q1, r1] = ts.basinScaling(W, b0, Idx = idx0, TYears = ep, PerMonth = true);
[q2, r2] = shLowLevel.basinScaling(W, b0, ts, Idx = idx0, TYears = ep, ...
    PerMonth = true);
verifyTrue(testCase, isequaln(q1, q2) && isequaln(r1, r2), ...
    'ts.basinScaling is not the lane with PerMonth');
% buildCondFun on a series of another radius
t6 = wp7Series(6, 3, 126);
t6 = shSeries(t6.Cs, Ss = t6.Ss, Epochs = t6.epochs, R = 6371000);
idx6 = shLowLevel.shIndex(6);
kn = -0.3 * ones(7, 1);
[c1, h1] = t6.buildCondFun(kn = kn, Psi0Km = 2000);
[c2, h2] = shLowLevel.buildCondFun(idx6, kn = kn, Psi0Km = 2000, ...
    GM = t6.GM, R = 6371000);
rng(127);
A = randn(idx6.P, 2 * idx6.P);
C = A * A' / (2 * idx6.P);
verifyTrue(testCase, isequaln(c1(C), c2(C)) && isequaln(h1, h2), ...
    'ts.buildCondFun is not the lane with the series'' GM and R');
end

function testDesignFilterRefusesANaNSigma(testCase)
%TESTDESIGNFILTERREFUSESANANSIGMA a NaN sigma failed "<= 0" as well, so
%   before v5.24.0 it passed the guard and made its whole block NaN, with
%   no error. It is refused as badSigma now, like a non-positive one.
sc = 3e-11 * ones(5);
sc(4, 2) = NaN;
verifyError(testCase, @() shLowLevel.designFilter(sc, 3e-11 * ones(5)), ...
    'shLowLevel:designFilter:badSigma');
verifyError(testCase, @() shLowLevel.designFilter(nan(5), nan(5)), ...
    'shLowLevel:designFilter:badSigma');
end

% ------------------------------------- v5.24.1: DRIVEN, the first batch
% error_id_audit's DRIVEN rule asks that every identifier the toolbox
% raises be named by a test. Three documented identifiers could never be
% raised - vdkApply:badSize, signalVarianceKaula:badRange and
% obpChain:emptyRefPeriod threw on a non-scalar format argument - and each
% sat in a guard no test drove. These four tests drive the cheapest guards
% of the backlog, each with the smallest input that reaches it; every call
% was checked against the guards above it in its function.

function testDrivenGuardsOfTheStatisticsLanes(testCase)
%TESTDRIVENGUARDSOFTHESTATISTICSLANES comparison, statistics and
%   time-series lanes refuse what they cannot use, by their own identifier.
ts8 = wp7Series(3, 8, 131);
verifyError(testCase, @() shLowLevel.compareSeries({ts8}), ...
    'shLowLevel:compareSeries:needTwo');
verifyError(testCase, @() shLowLevel.compareSeries({ts8, 5}), ...
    'shLowLevel:compareSeries:badInput');
verifyError(testCase, @() shLowLevel.compareSeries({ts8, ts8}), ...
    'shLowLevel:compareSeries:tooFewEpochs');            % 8 common < 12
verifyError(testCase, @() shLowLevel.spatialStats(ones(3, 4), ones(3, 5), ...
    1:3, 1:4), 'shLowLevel:spatialStats:sizeMismatch');
verifyError(testCase, @() shLowLevel.spatialStats(ones(3, 4), ones(3, 4), ...
    1:3, 1:4, Weights = ones(2, 2)), 'shLowLevel:spatialStats:badWeights');
verifyError(testCase, @() shLowLevel.spatialStats(nan(3, 4), ones(3, 4), ...
    1:3, 1:4), 'shLowLevel:spatialStats:emptyMask');
verifyError(testCase, @() shLowLevel.nashSutcliffe(1:5, 1:4), ...
    'shLowLevel:nashSutcliffe:sizeMismatch');
verifyError(testCase, @() shLowLevel.diffSpectrum(zeros(3), zeros(3), ...
    zeros(4), zeros(4)), 'shLowLevel:diffSpectrum:sizeMismatch');
verifyError(testCase, @() shLowLevel.taylorDiagram(1, [1 2], 0.5), ...
    'shLowLevel:taylorDiagram:sizeMismatch');            % before any figure
verifyError(testCase, @() shLowLevel.effectiveCorr((1:5)', (1:5)'), ...
    'shLowLevel:effectiveCorr:tooShort');
verifyError(testCase, @() shLowLevel.threeCorneredHat(randn(5, 3)), ...
    'shLowLevel:threeCorneredHat:tooShort');             % T x N, 5 < 12
verifyError(testCase, @() shLowLevel.estimateVAR(randn(3, 2)), ...
    'shLowLevel:estimateVAR:tooShort');                  % T = 2 <= Order + 1
verifyError(testCase, @() shLowLevel.eofAnalysis(wp7Series(3, 2, 132)), ...
    'shLowLevel:eofAnalysis:tooFewEpochs');
verifyWarning(testCase, @() shLowLevel.fitDeterministicModel(randn(1, 2), ...
    [2010; 2011]), 'shLowLevel:fitDeterministicModel:fewEpochs');
verifyError(testCase, @() shLowLevel.eofSeparate(randn(4, 6), ones(3, 1)), ...
    'shLowLevel:eofSeparate:badSize');
verifyError(testCase, @() shLowLevel.hydroExtremeIndex(randn(5, 1), (1:4)'), ...
    'shLowLevel:hydroExtremeIndex:badSize');
end

function testDrivenGuardsOfTheSpectralLanes(testCase)
%TESTDRIVENGUARDSOFTHESPECTRALLANES uncertainty, normal-equation, filter
%   and kernel lanes refuse inconsistent sizes and missing inputs.
g = wp7Series(3, 1, 133).at(1);
idx = shLowLevel.shIndex(3);
fun = @(gs) gs.C(3, 1);
verifyError(testCase, @() shLowLevel.mcPropagate(fun, g, Cov = eye(3)), ...
    'shLowLevel:mcPropagate:needIdx');
verifyError(testCase, @() shLowLevel.mcPropagate(fun, g, Cov = eye(2), ...
    Idx = idx), 'shLowLevel:mcPropagate:badCov');
verifyError(testCase, @() shLowLevel.mcPropagate(fun, g, Cov = -eye(idx.P), ...
    Idx = idx), 'shLowLevel:mcPropagate:covNotPD');
verifyError(testCase, @() shLowLevel.mcPropagate(fun, ...
    shCoefficients(g.C, g.S)), 'shLowLevel:mcPropagate:noSigmas');
verifyError(testCase, @() shLowLevel.neqCombine(struct('N', {})), ...
    'shLowLevel:neqCombine:empty');
two = [struct('N', eye(2), 'b', [1; 2]), struct('N', eye(2), 'b', [2; 1])];
verifyError(testCase, @() shLowLevel.neqCombine(two, Weights = [1; 2; 3]), ...
    'shLowLevel:neqCombine:badWeights');
verifyError(testCase, @() shLowLevel.neqCombine( ...
    [struct('N', eye(2), 'b', [1; 2]), struct('N', eye(3), 'b', [1; 2; 3])]), ...
    'shLowLevel:neqCombine:sizeMismatch');
verifyError(testCase, @() shLowLevel.neqCombine(struct('M', eye(2), ...
    'x', [1; 2])), 'shLowLevel:neqCombine:notNEQ');        % no kind "NEQ"
verifyError(testCase, @() shLowLevel.neqCombine(struct('foo', 1)), ...
    'shLowLevel:neqCombine:badInput');
verifyError(testCase, @() shLowLevel.designFilter(ones(4), ones(5)), ...
    'shLowLevel:designFilter:sizeMismatch');
verifyError(testCase, @() shLowLevel.designFilter(ones(4), ones(4), ...
    DegVar = [1 2]), 'shLowLevel:designFilter:badDegVar');
% a nmax-4 filter asked to read its noise in a nmax-3 index
verifyError(testCase, @() shLowLevel.designFilter(ones(5), ones(5), ...
    Noise = eye(idx.P), Idx = idx), 'shLowLevel:designFilter:idxMiss');
verifyError(testCase, @() shLowLevel.ylm([0; 1], 0, shLowLevel.shIndex(2)), ...
    'shLowLevel:ylm:sizeMismatch');
verifyError(testCase, @() shLowLevel.slepianProject(zeros(4), zeros(4), ...
    zeros(3, 2), idx), 'shLowLevel:slepianProject:sizeMismatch');
verifyError(testCase, @() shLowLevel.poleTideConvert(zeros(2), zeros(2), 2010), ...
    'shLowLevel:poleTideConvert:badSize');
verifyError(testCase, @() shLowLevel.poleTideConvert( ...
    shCoefficients(zeros(4), zeros(4))), 'shLowLevel:poleTideConvert:noEpoch');
verifyError(testCase, @() shLowLevel.errorMap(eye(2), idx, 0, 0), ...
    'shLowLevel:errorMap:badSize');
verifyError(testCase, @() shLowLevel.kernelFactors("geoid", 5, 3.986004415e14, ...
    6378136.3, hn = [1 2]), 'shLowLevel:kernelFactors:hnTooShort');
verifyError(testCase, @() shLowLevel.seaLevelFingerprint(@(la, lo) la > 0, ...
    @(la, lo) la < 0, shLowLevel.shIndex(4, Nmin = 0), kn = zeros(2, 1), ...
    hn = zeros(5, 1)), 'shLowLevel:seaLevelFingerprint:missingLoveNumbers');
verifyError(testCase, @() shLowLevel.buildCondFun(shLowLevel.shIndex(4), ...
    kn = -0.3 * ones(5, 1), Regions = [1 2 3]), 'shLowLevel:buildCondFun:badRegions');
end

function testDrivenGuardsOfTheGridLanes(testCase)
%TESTDRIVENGUARDSOFTHEGRIDLANES the grid lanes refuse a grid, mask or
%   kernel that does not fit, before any analysis runs.
verifyError(testCase, @() shLowLevel.gridScaling(zeros(3, 4), 1:4, 1:4), ...
    'shLowLevel:gridScaling:badSize');
verifyError(testCase, @() shLowLevel.gridScaling(zeros(3, 4, 2), [-30 0 30], ...
    1:4), 'shLowLevel:gridScaling:badNmax');             % 3 latitudes: nmax 1
verifyError(testCase, @() shLowLevel.oceanRMS(zeros(3, 4), 1:3, 1:4, ...
    true(2, 2)), 'shLowLevel:oceanRMS:badMask');
verifyError(testCase, @() shLowLevel.leakageCorrect(zeros(3, 4), [-30 0 30], ...
    1:4), 'shLowLevel:leakageCorrect:badNmax');
verifyError(testCase, @() shLowLevel.leakageCorrect(zeros(5, 4), -60:30:60, ...
    1:4, Mask = true(2, 2)), 'shLowLevel:leakageCorrect:badMask');
verifyError(testCase, @() shLowLevel.estimateDegree1(wp7Series(3, 2, 134), ...
    true(2, 2), kn = [0; 0.021; -0.3054; -0.196]), ...
    'shLowLevel:estimateDegree1:badMask');
f = [tempname, '.nc'];
verifyError(testCase, @() shLowLevel.writeGrid(f, zeros(3, 4), (1:2)', ...
    (1:4)'), 'shLowLevel:writeGrid:badSize');
idx0 = shLowLevel.shIndex(3, Nmin = 0);
tsM = wp7Series(3, 4, 135);
b = ones(idx0.P, 1);
verifyError(testCase, @() shLowLevel.basinScaling("x", b, tsM), ...
    'shLowLevel:basinScaling:badOp');
verifyError(testCase, @() shLowLevel.basinScaling(eye(idx0.P), b, tsM), ...
    'shLowLevel:basinScaling:needIdx');
verifyError(testCase, @() shLowLevel.basinScaling(eye(idx0.P), b, tsM, ...
    Idx = idx0, TYears = [1900 1901 1902]), 'shLowLevel:basinScaling:tooFewMatches');
end

function testDrivenGuardsOfTheClasses(testCase)
%TESTDRIVENGUARDSOFTHECLASSES class methods refuse mismatched operands,
%   impossible truncations, missing epochs and unknown choices.
ts = wp7Series(3, 8, 136);
g4 = wp7Series(4, 1, 137).at(1);
verifyError(testCase, @() ts - g4, 'shSeries:minus:sizeMismatch');
shifted = shSeries(ts.Cs, Ss = ts.Ss, Epochs = ts.epochs + 0.5);
verifyError(testCase, @() ts - shifted, 'shSeries:minus:epochMismatch');
verifyError(testCase, @() minus(ts, 5), 'shSeries:minus:badInput');
verifyError(testCase, @() ts.truncate(10), 'shSeries:truncate:badTruncation');
nanEp = shSeries(ts.Cs, Ss = ts.Ss, Epochs = [NaN; ts.epochs(2:end)]);
verifyError(testCase, @() nanEp.mean(Estimator = "model"), 'shSeries:mean:noEpoch');
verifyError(testCase, @() nanEp.removeAlias(), 'shSeries:removeAlias:noEpoch');
verifyError(testCase, @() ts.trendBreaks(Breaks = double.empty(1, 0)), ...
    'shSeries:trendBreaks:noBreaks');
g = ts.at(1);
verifyError(testCase, @() g.vec(shLowLevel.shIndex(10)), 'shCoefficients:vec:badIndex');
verifyError(testCase, @() plus(g, 5), 'shCoefficients:operands:badInput');
clim = wp7Series(3, 24, 138).climatology();
verifyError(testCase, @() clim.amplitudeMap("weird", -60:30:60, 0:90:270), ...
    'shClimatology:amplitudeMap:badInput');
end

% ------------------------------------------- WP8 8a: the regional basis
function testRegionalRoutesAreTheirLanes(testCase)
%TESTREGIONALROUTESARETHEIRLANES ts/g.regionalBasis are
%   shLowLevel.regionalBasis on the object's own index, and
%   ts/g.regionalProject are shLowLevel.regionalProject, bitwise, with
%   options and without - so neither grew a default of its own.
ts = wp7Series(12, 3, 120);
g = ts.at(1);
cap = @(la, lo) double(la > 60);
idx = shLowLevel.shIndex(12);
B1 = ts.regionalBasis(cap);
B2 = shLowLevel.regionalBasis(idx, cap);
verifyTrue(testCase, isequaln(B1, B2), 'ts.regionalBasis is not the lane');
verifyTrue(testCase, isequaln(g.regionalBasis(cap), B2), ...
    'g.regionalBasis is not the lane');
idx0 = shLowLevel.shIndex(12, Nmin = 0);
S1 = ts.regionalBasis(cap, Nmin = 0, Type = "slepian", NKeep = 4, BufferKm = 0);
S2 = shLowLevel.regionalBasis(idx0, cap, Type = "slepian", NKeep = 4, BufferKm = 0);
% isequaln: a Slepian basis carries NaN in level and nGlobal (no rbf grid),
% and isequal is false on NaN whatever the bits
verifyTrue(testCase, isequaln(S1, S2), 'ts.regionalBasis with options is not the lane');
[a1, r1] = ts.regionalProject(B1);
[a2, r2] = shLowLevel.regionalProject(ts.Cs, ts.Ss, B2);
verifyTrue(testCase, isequal(a1, a2) && isequal(r1, r2), ...
    'ts.regionalProject is not the lane');
verifySize(testCase, a1, [B1.K, 3]);
[c1, q1] = g.regionalProject(S1);
[c2, q2] = shLowLevel.regionalProject(g.C, g.S, S2);
verifyTrue(testCase, isequal(c1, c2) && isequal(q1, q2), ...
    'g.regionalProject is not the lane');
end

function testRegionalBasisIDs(testCase)
%TESTREGIONALBASISIDS Every documented identifier of readBasin,
%   regionalBasis and regionalProject, each driven by the guard it names.
idx = shLowLevel.shIndex(12);
cap = @(la, lo) double(la > 60);
verifyError(testCase, @() shLowLevel.regionalBasis(idx, []), ...
    'shLowLevel:regionalBasis:missingRegion');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, ...
    @(la, lo) double(la > 89.99), BufferKm = 0), ...
    'shLowLevel:regionalBasis:emptyRegion');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, ...
    Kernel = "amplitude"), 'shLowLevel:regionalBasis:badAmplitude');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, ...
    DegreeAmplitude = ones(13, 1)), 'shLowLevel:regionalBasis:badAmplitude');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, ...
    Type = "slepian", Threshold = 1.5), 'shLowLevel:regionalBasis:badThreshold');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, ...
    Type = "slepian", Threshold = 0.5, NKeep = 2), ...
    'shLowLevel:regionalBasis:badThreshold');
B = shLowLevel.regionalBasis(idx, cap, Type = "sh");
verifyEqual(testCase, B.K, idx.P);
verifyError(testCase, @() shLowLevel.regionalProject(zeros(5), zeros(5), B), ...
    'shLowLevel:regionalProject:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalProject(zeros(13), zeros(13), ...
    struct('T', 1)), 'shLowLevel:regionalProject:badBasis');
verifyError(testCase, @() shLowLevel.readBasin("No Such River"), ...
    'shLowLevel:readBasin:unknownBasin');
verifyError(testCase, @() shLowLevel.readBasin("River"), ...
    'shLowLevel:readBasin:ambiguousBasin');
verifyError(testCase, @() shLowLevel.readBasin("Elbe", File = "nope.json"), ...
    'shLowLevel:readBasin:missingFile');
f = [tempname '.json'];
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
fid = fopen(f, 'w');
fprintf(fid, ['{"type":"FeatureCollection","features":[{"type":"Feature",' ...
    '"properties":{"name":"Spot"},"geometry":{"type":"Point",' ...
    '"coordinates":[10,50]}}]}']);
fclose(fid);
verifyError(testCase, @() shLowLevel.readBasin("Spot", File = f), ...
    'shLowLevel:readBasin:badGeometry');
end

function testRegionalBasisMasconRouteAndIDs(testCase)
%TESTREGIONALBASISMASCONROUTEANDIDS The mascon type's two new
%   identifiers, each driven by the guard it names, the badAmplitude guard
%   it adds, the CM-frame Love numbers it accepts from degree 2, and the
%   class routes forwarding CapRadiusKm and kn to the lane bitwise.
idx = shLowLevel.shIndex(12);
cap = @(la, lo) double(la > 60);
n = (0:12)';
kn = -0.30 * n ./ (n + 3.0);
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Type = "mascon"), ...
    'shLowLevel:regionalBasis:badLoveNumbers');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Type = "mascon", ...
    kn = kn(1:12)), 'shLowLevel:regionalBasis:badLoveNumbers');
knBad = kn; knBad(4) = -1;                        % 1 + k_3 = 0
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Type = "mascon", ...
    kn = knBad), 'shLowLevel:regionalBasis:badLoveNumbers');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, kn = kn), ...
    'shLowLevel:regionalBasis:badLoveNumbers');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, CapRadiusKm = 300), ...
    'shLowLevel:regionalBasis:badCapRadius');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Type = "mascon", ...
    kn = kn, CapRadiusKm = 20100), 'shLowLevel:regionalBasis:badCapRadius');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Type = "mascon", ...
    kn = kn, DegreeAmplitude = ones(13, 1)), ...
    'shLowLevel:regionalBasis:badAmplitude');
% a CM-frame set (k_1 = -1) is not read below the index's first degree
knCM = kn; knCM(2) = -1;
M1 = shLowLevel.regionalBasis(idx, cap, Type = "mascon", kn = knCM);
M2 = shLowLevel.regionalBasis(idx, cap, Type = "mascon", kn = kn);
verifyTrue(testCase, isequal(M1.T, M2.T), 'k_1 entered a basis without degree 1');
verifyEqual(testCase, M2.type, "mascon");
verifyTrue(testCase, all(isfinite(M2.T), 'all'));
ts = wp7Series(12, 3, 120);
g = ts.at(1);
B1 = ts.regionalBasis(cap, Type = "mascon", kn = kn, CapRadiusKm = 500);
B2 = shLowLevel.regionalBasis(idx, cap, Type = "mascon", kn = kn, CapRadiusKm = 500);
verifyTrue(testCase, isequaln(B1, B2), 'ts.regionalBasis is not the lane for mascon');
verifyTrue(testCase, isequaln(g.regionalBasis(cap, Type = "mascon", kn = kn, ...
    CapRadiusKm = 500), B2), 'g.regionalBasis is not the lane for mascon');
verifyEqual(testCase, B2.capRadiusKm, 500);
R0 = shLowLevel.regionalBasis(idx, cap);
verifyTrue(testCase, isnan(R0.capRadiusKm));
end

function testRegionalBasisOceanRouteAndIDs(testCase)
%TESTREGIONALBASISOCEANROUTEANDIDS WP9 9h: the class routes forward
%   Ocean and hn to the lane - bitwise - regionalKalman reports the land
%   mean the coefficients carry, and the new and widened guards are driven
%   by the identifiers they name.
idx = shLowLevel.shIndex(6);
cap = @(la, lo) double(la > 50);
ocean = @(la, lo) la < 40;
n = (0:6)';
kn = -0.30 * n ./ (n + 3.0);
hn = -0.90 * n ./ (n + 2.0) - 0.1;
ts = wp7Series(6, 30, 156);
tsm = wp7Series(6, 120, 157);
g = ts.at(1);
B1 = ts.regionalBasis(cap, Ocean = ocean, kn = kn, hn = hn);
B2 = shLowLevel.regionalBasis(idx, cap, Ocean = ocean, kn = kn, hn = hn);
verifyTrue(testCase, isequaln(B1, B2), 'ts.regionalBasis is not the lane with Ocean');
verifyTrue(testCase, isequaln(g.regionalBasis(cap, Ocean = ocean, kn = kn, ...
    hn = hn), B2), 'g.regionalBasis is not the lane with Ocean');
[~, out] = ts.regionalKalman(B2, ModelSeries = tsm, Climatology = false);
verifyTrue(testCase, isequal(out.landMean.mean, B2.fingerprint.coreLandEWH * out.a), ...
    'landMean is not coreLandEWH * a');
fL = B2.fingerprint.coreLandEWH;
% 1e-10: the same smoothed covariance through two products (rounding)
verifyLessThan(testCase, abs(out.landMean.sigma(end) - sqrt(fL * out.covLast * fL')) / ...
    out.landMean.sigma(end), 1e-10);
[~, o0] = ts.regionalKalman(shLowLevel.regionalBasis(idx, cap), ModelSeries = tsm, ...
    Climatology = false);
verifyTrue(testCase, isempty(o0.landMean));
verifyError(testCase, @() shLowLevel.regionalBasis(idx, [], Type = "sh", ...
    Ocean = ocean, kn = kn, hn = hn), 'shLowLevel:regionalBasis:badOcean');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, ...
    Ocean = @(la, lo) true(size(la)), kn = kn, hn = hn), ...
    'shLowLevel:regionalBasis:badOcean');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Ocean = ocean, ...
    kn = kn), 'shLowLevel:regionalBasis:badLoveNumbers');
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, hn = hn), ...
    'shLowLevel:regionalBasis:badLoveNumbers');
knCM = kn;
knCM(2) = -1;                                   % 1 + k_1 = 0
verifyError(testCase, @() shLowLevel.regionalBasis(idx, cap, Ocean = ocean, ...
    kn = knCM, hn = hn), 'shLowLevel:regionalBasis:badLoveNumbers');
end

function testOceanValidationIDs(testCase)
%TESTOCEANVALIDATIONIDS WP9 9j: every identifier of seaLevelBudget and
%   bprCompare is driven by the guard it names.
t = 2003 + ((1:30)' - 0.5) / 12;
ok = struct('epochs', t, 'value', sin(t));
verifyError(testCase, @() shLowLevel.seaLevelBudget(struct('epochs', t), ok, ok), ...
    'shLowLevel:seaLevelBudget:badInput');
verifyError(testCase, @() shLowLevel.seaLevelBudget(struct('epochs', t, ...
    'value', [sin(t); 1]), ok, ok), 'shLowLevel:seaLevelBudget:badInput');
short = struct('epochs', t(1:20), 'value', sin(t(1:20)));
verifyError(testCase, @() shLowLevel.seaLevelBudget(short, ok, ok), ...
    'shLowLevel:seaLevelBudget:tooFewEpochs');
td = t;
td(6) = td(5) + 0.01;                           % two epochs near one
dup = struct('epochs', td, 'value', sin(td));
verifyError(testCase, @() shLowLevel.seaLevelBudget(ok, dup, ok), ...
    'shLowLevel:seaLevelBudget:ambiguousEpochs');
verifyError(testCase, @() shLowLevel.seaLevelBudget(dup, ok, ok), ...
    'shLowLevel:seaLevelBudget:ambiguousEpochs');
lat = (-80:20:80)';
lon = (10:20:350)';
grid = randn(numel(lat), numel(lon), 30);
obp = struct('grid', grid, 'lat', lat, 'lon', lon, 'epochs', t);
st = struct('lat', 0, 'lon', 30, 'epochs', t, 'value', randn(30, 1));
verifyError(testCase, @() shLowLevel.bprCompare(struct('grid', grid), st), ...
    'shLowLevel:bprCompare:badInput');
verifyError(testCase, @() shLowLevel.bprCompare(obp, struct('lat', [0 1], 'lon', 30, ...
    'epochs', t, 'value', randn(30, 1))), 'shLowLevel:bprCompare:badInput');
verifyError(testCase, @() shLowLevel.bprCompare(struct('grid', NaN(size(grid)), ...
    'lat', lat, 'lon', lon, 'epochs', t), st), 'shLowLevel:bprCompare:noOcean');
verifyError(testCase, @() shLowLevel.bprCompare(obp, struct('lat', 0, 'lon', 30, ...
    'epochs', t(1:5), 'value', randn(5, 1))), 'shLowLevel:bprCompare:tooFewEpochs');
verifyError(testCase, @() shLowLevel.bprCompare(obp, struct('lat', 0, 'lon', 30, ...
    'epochs', td, 'value', randn(30, 1))), 'shLowLevel:bprCompare:ambiguousEpochs');
verifyError(testCase, @() shLowLevel.bprCompare(struct('grid', grid, 'lat', lat, ...
    'lon', lon, 'epochs', td), st), 'shLowLevel:bprCompare:ambiguousEpochs');
end

function testBackgroundErrorCovRefusesBadInput(testCase)
%TESTBACKGROUNDERRORCOVREFUSESBADINPUT 6.0.5: the review's guards, each
%   driven by its identifier - GM or R that differ, a NaN coefficient, an
%   epoch that pairs with two; and AddNoiseCov / ProcessCov that are not
%   symmetric, or a noise covariance plus AddNoiseCov that is not
%   definite, refused before any filter work.
tsA = wp7Series(6, 30, 162);
tsB = wp7Series(6, 30, 163);
tsR = shSeries(tsB.Cs, Ss = tsB.Ss, Epochs = tsB.epochs, GM = tsB.GM, R = 6378137);
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, tsR), ...
    'shLowLevel:backgroundErrorCov:constantsMismatch');
Cn = tsB.Cs;
Cn(3, 1, 5) = NaN;
tsN = shSeries(Cn, Ss = tsB.Ss, Epochs = tsB.epochs, GM = tsB.GM, R = tsB.R);
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, tsN), ...
    'shLowLevel:backgroundErrorCov:nonFinite');
ep = tsB.epochs(:);
ep(6) = ep(5) + 0.1 / 365.25;                   % two epochs of B near one of A
tsD = shSeries(tsB.Cs, Ss = tsB.Ss, Epochs = ep, GM = tsB.GM, R = tsB.R);
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, tsD), ...
    'shLowLevel:backgroundErrorCov:ambiguousEpochs');
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsD, tsA), ...
    'shLowLevel:backgroundErrorCov:ambiguousEpochs');
tsm = wp7Series(6, 120, 164);
B = tsA.regionalBasis(@(la, lo) double(la > 50));
P = B.idx.P;
Ca = eye(P) * 1e-20;
Ca(1, 2) = 1e-21;                               % not symmetric
verifyError(testCase, @() shLowLevel.regionalKalman(tsA, B, ModelSeries = tsm, ...
    AddNoiseCov = Ca), 'shLowLevel:regionalKalman:badAddNoiseCov');
verifyError(testCase, @() shLowLevel.regionalKalman(tsA, B, ModelSeries = tsm, ...
    ProcessCov = Ca), 'shLowLevel:regionalKalman:badPrior');
Ci = zeros(P);
Ci(1:2, 1:2) = [1 5; 5 1] * 1e-20;              % symmetric, indefinite
verifyError(testCase, @() shLowLevel.regionalKalman(tsA, B, ModelSeries = tsm, ...
    NoiseCov = 1e-24, AddNoiseCov = Ci), 'shLowLevel:regionalKalman:badAddNoiseCov');
end

function testBackgroundErrorCovRouteAndIDs(testCase)
%TESTBACKGROUNDERRORCOVROUTEANDIDS WP9 9i: ts.backgroundErrorCov is the
%   lane - bitwise, with options and without - ts.regionalKalman forwards
%   AddNoiseCov, and every new identifier is driven by its guard.
tsA = wp7Series(6, 30, 158);
tsB = wp7Series(6, 30, 159);
[C1, i1] = tsA.backgroundErrorCov(tsB, Shrinkage = 0.2, Structure = "full");
[C2, i2] = shLowLevel.backgroundErrorCov(tsA, tsB, Shrinkage = 0.2, Structure = "full");
verifyTrue(testCase, isequal(C1, C2) && isequaln(i1, i2), ...
    'ts.backgroundErrorCov is not the lane');
verifyTrue(testCase, isequal(tsA.backgroundErrorCov(tsB), ...
    shLowLevel.backgroundErrorCov(tsA, tsB)), 'the default route is not the lane');
tsm = wp7Series(6, 120, 160);
B = tsA.regionalBasis(@(la, lo) double(la > 50));
[a1, o1] = tsA.regionalKalman(B, ModelSeries = tsm, Climatology = false, AddNoiseCov = C1);
[a2, o2] = shLowLevel.regionalKalman(tsA, B, ModelSeries = tsm, Climatology = false, ...
    AddNoiseCov = C1);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with AddNoiseCov is not the lane');
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, 1), ...
    'shLowLevel:backgroundErrorCov:badSeries');
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, wp7Series(5, 30, 161)), ...
    'shLowLevel:backgroundErrorCov:badSeries');
tsLate = shSeries(tsB.Cs, Ss = tsB.Ss, Epochs = tsB.epochs + 50);
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, tsLate), ...
    'shLowLevel:backgroundErrorCov:tooFewEpochs');
verifyError(testCase, @() shLowLevel.regionalKalman(tsA, B, ModelSeries = tsm, ...
    AddNoiseCov = C1(1:end - 1, 1:end - 1)), 'shLowLevel:regionalKalman:badAddNoiseCov');
K = B.K;
rec = struct('N', eye(K), 'b', zeros(K, 1), 'epoch', 2010);
verifyError(testCase, @() shLowLevel.regionalKalman(rec, B, ModelSeries = tsm, ...
    AddNoiseCov = C1), 'shLowLevel:regionalKalman:badAddNoiseCov');
end

% ------------------------------------------- WP8 8b: the process model
function testRegionalProcessModelRouteAndIDs(testCase)
%TESTREGIONALPROCESSMODELROUTEANDIDS ts.regionalProcessModel is the lane,
%   bitwise, with options and without; and every identifier of the lane
%   and of estimateVAR's new option is driven by the guard it names.
ts = wp7Series(8, 40, 130);
B = ts.regionalBasis([], Type = "sh");
[m1, i1] = ts.regionalProcessModel(B, Shrink = 1e-3);
[m2, i2] = shLowLevel.regionalProcessModel(ts, B, Shrink = 1e-3);
verifyTrue(testCase, isequaln(m1, m2) && isequaln(i1, i2), ...
    'ts.regionalProcessModel is not the lane');
[m1, i1] = ts.regionalProcessModel(B, Shrink = 1e-3, QScale = 5, ...
    Structure = "diagonal");
[m2, i2] = shLowLevel.regionalProcessModel(ts, B, Shrink = 1e-3, ...
    QScale = 5, Structure = "diagonal");
verifyTrue(testCase, isequaln(m1, m2) && isequaln(i1, i2), ...
    'ts.regionalProcessModel with options is not the lane');
verifyError(testCase, @() shLowLevel.regionalProcessModel(ts, struct('T', 1)), ...
    'shLowLevel:regionalProcessModel:badBasis');
B12 = shLowLevel.regionalBasis(shLowLevel.shIndex(12), [], Type = "sh");
verifyError(testCase, @() shLowLevel.regionalProcessModel(ts, B12), ...
    'shLowLevel:regionalProcessModel:nmaxMismatch');
verifyError(testCase, @() shLowLevel.regionalProcessModel(ts, B, ...
    GroundNoise = 0.02), 'shLowLevel:regionalProcessModel:missingLoveNumbers');
verifyError(testCase, @() shLowLevel.estimateVAR(randn(3, 50), ...
    Sigma0Add = eye(2)), 'shLowLevel:estimateVAR:badSigma0Add');
end

% ------------------------------------------- WP8 8c: the observations
function testRegionalNEQRouteAndIDs(testCase)
%TESTREGIONALNEQROUTEANDIDS g.regionalNEQ is the lane's "solution" kind
%   with the field's coefficients and squared formal sigmas, bitwise, and
%   with an explicit Cov; every identifier is driven by the guard it names.
ts = wp7Series(8, 1, 140);
g = ts.at(1);
idx = shLowLevel.shIndex(8);
B = g.regionalBasis(@(la, lo) double(la > 60));
l = shLowLevel.vecFromCS(g.C, g.S, idx);
c = shLowLevel.vecFromCS(g.sigmaC, g.sigmaS, idx) .^ 2;
[r1, i1] = g.regionalNEQ(B);
[r2, i2] = shLowLevel.regionalNEQ(B, "solution", Solution = l, Cov = c);
verifyTrue(testCase, isequaln(r1, r2) && isequaln(i1, i2), 'g.regionalNEQ is not the lane');
r1 = g.regionalNEQ(B, Cov = 2 * c, Name = "grace");
r2 = shLowLevel.regionalNEQ(B, "solution", Solution = l, Cov = 2 * c, Name = "grace");
verifyTrue(testCase, isequaln(r1, r2), 'g.regionalNEQ with options is not the lane');
g0 = shCoefficients(g.C, g.S, GM = g.GM, R = g.R);
verifyError(testCase, @() g0.regionalNEQ(B), 'shCoefficients:regionalNEQ:noSigmas');
P = idx.P;
pts = {"LatDeg", [70; 75], "LonDeg", [10; 20]};
verifyError(testCase, @() shLowLevel.regionalNEQ(struct('a', 1), "neq"), ...
    'shLowLevel:regionalNEQ:badBasis');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "solution", Solution = l), ...
    'shLowLevel:regionalNEQ:missingInput');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq"), ...
    'shLowLevel:regionalNEQ:missingInput');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq", NEQ = struct('q', 1)), ...
    'shLowLevel:regionalNEQ:missingInput');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "solution", ...
    Solution = ones(P - 1, 1), Cov = 1), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq", ...
    NEQ = struct('N', eye(3), 'b', ones(3, 1))), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "solution", Solution = l, ...
    Cov = eye(3)), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", Values = [1; 2], ...
    LatDeg = [70; 75], LonDeg = 10, Cov = 1, Quantity = "potential"), ...
    'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = [1; 2; 3], ...
    Cov = 1, Quantity = "potential"), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = 1, ...
    Cov = 1, Quantity = "potential", Combine = [1 -1 0]), ...
    'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = [1; 2], ...
    Cov = 1, Quantity = "potential", Direction = [1 0 0]), ...
    'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "solution", Solution = l, ...
    Cov = -c), 'shLowLevel:regionalNEQ:notPositiveDefinite');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = [1; 2], ...
    Cov = [1 2; 2 1], Quantity = "potential"), ...
    'shLowLevel:regionalNEQ:notPositiveDefinite');
kn = -0.3 * (0:8)' ./ ((0:8)' + 3);
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = [1; 2], ...
    Cov = 1, kn = kn, Height = 1000), 'shLowLevel:regionalNEQ:noRadialLaw');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", pts{:}, Values = [1; 2], ...
    Cov = 1, kn = kn, Direction = [0 0 1; 0 0 1]), ...
    'shLowLevel:regionalNEQ:noRadialLaw');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "points", Values = [1; 2], ...
    LatDeg = [90; 75], LonDeg = [10; 20], Cov = 1, Quantity = "potential", ...
    Direction = [0 0 1; 0 0 1]), 'shLowLevel:regionalNEQ:poleDirection');
end

function testRegionalNEQFeedsNeqCombineAndTheFilter(testCase)
%TESTREGIONALNEQFEEDSNEQCOMBINEANDTHEFILTER Contributions of two kinds
%   combine in neqCombine with variance components (ltpl and nobs are
%   there), and a contribution's N and b update kalmanFilter in its
%   normal-equation mode - the two consumers row 8d will chain.
idx = shLowLevel.shIndex(10);
B = shLowLevel.regionalBasis(idx, @(la, lo) double(la > 55));
rng(26);
a0 = randn(B.K, 1) * 1e-10;
lat = 40 + 49 * rand(300, 1);
lon = 360 * rand(300, 1);
[~, info] = shLowLevel.regionalNEQ(B, "points", Values = zeros(300, 1), ...
    LatDeg = lat, LonDeg = lon, Quantity = "potential", Cov = 1);
yp = info.A * a0 + 1e-4 * randn(300, 1);
r1 = shLowLevel.regionalNEQ(B, "points", Values = yp, LatDeg = lat, ...
    LonDeg = lon, Quantity = "potential", Cov = 1e-8, Name = "points");
l = full(B.T * a0) + 1e-11 * randn(idx.P, 1);
r2 = shLowLevel.regionalNEQ(B, "solution", Solution = l, Cov = 1e-22);
[x, out] = shLowLevel.neqCombine([r1, r2]);
verifySize(testCase, x, [B.K, 1]);
verifyTrue(testCase, all(isfinite(out.sigma2)) && all(out.sigma2 > 0));
verifyEqual(testCase, out.names, ["points"; "solution"]);
X = randn(B.K, 200) * 1e-10;
model = shLowLevel.estimateVAR(X, Shrink = 1e-2);
obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, 3);
obs(2).N = r2.N;
obs(2).b = r2.b;
filt = shLowLevel.kalmanFilter(model, obs, StoreCov = "diag");
verifyEqual(testCase, filt.gap, [true false true]);
verifyTrue(testCase, all(isfinite(filt.xf(:))));
end

% ------------------------------------------- WP8 8d: the chain
function testRegionalKalmanRouteAndIDs(testCase)
%TESTREGIONALKALMANROUTEANDIDS ts.regionalKalman is the lane with the
%   series as the observations - bitwise, with options and with the lane's
%   defaults; every identifier of the lane, and rtsSmoother's new one, is
%   driven by the guard it names.
tsObs = wp7Series(6, 30, 150);
tsm = wp7Series(6, 120, 151);
B = tsObs.regionalBasis(@(la, lo) double(la > 50));
[a1, o1] = tsObs.regionalKalman(B, ModelSeries = tsm);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman is not the lane');
kn = -0.3 * (0:6)' ./ ((0:6)' + 3);
opt = {"Shrink", 1e-3, "QScale", 3, "Lag", 2, "Climatology", false};
[a1, o1] = tsObs.regionalKalman(B, opt{:}, ModelSeries = tsm, kn = kn);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, opt{:}, ModelSeries = tsm, kn = kn);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with options is not the lane');
verifyNotEmpty(testCase, o1.basin);
K = B.K;
rec = struct('N', eye(K), 'b', zeros(K, 1), 'epoch', 2005.5);
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, struct('T', 1), ...
    ModelSeries = tsm), 'shLowLevel:regionalKalman:badBasis');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B), ...
    'shLowLevel:regionalKalman:missingModel');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ...
    ModelSeries = tsm.truncate(5)), 'shLowLevel:regionalKalman:nmaxMismatch');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs.truncate(5), B, ...
    ModelSeries = tsm), 'shLowLevel:regionalKalman:nmaxMismatch');
verifyError(testCase, @() shLowLevel.regionalKalman(5, B, ModelSeries = tsm), ...
    'shLowLevel:regionalKalman:badInput');
verifyError(testCase, @() shLowLevel.regionalKalman(rmfield(rec, 'epoch'), B, ...
    ModelSeries = tsm), 'shLowLevel:regionalKalman:badRecord');
verifyError(testCase, @() shLowLevel.regionalKalman(struct('N', eye(2), ...
    'b', [0; 0], 'epoch', 2005.5), B, ModelSeries = tsm), ...
    'shLowLevel:regionalKalman:badRecord');
verifyError(testCase, @() shLowLevel.regionalKalman([rec, rec], B, ...
    ModelSeries = tsm), 'shLowLevel:regionalKalman:badRecord');
tsNo = shSeries(tsObs.Cs, Ss = tsObs.Ss, Epochs = tsObs.epochs);
verifyError(testCase, @() shLowLevel.regionalKalman(tsNo, B, ModelSeries = tsm), ...
    'shLowLevel:regionalKalman:noNoise');
filt = struct('storeCov', "full", 'B', 0.5, 'P', 1, 'xf', [1 2], ...
    'xp', [1 2], 'Pf', ones(1, 1, 2), 'Pp', ones(1, 1, 2), 'order', 1);
verifyError(testCase, @() shLowLevel.rtsSmoother(filt, Functionals = ones(2)), ...
    'shLowLevel:rtsSmoother:badFunctionals');
end

% ------------------------------------------- WP8 8e: remove-compute-restore
function testRegionalKalmanBackgroundRouteAndIDs(testCase)
%TESTREGIONALKALMANBACKGROUNDROUTEANDIDS ts.regionalKalman forwards
%   Background to the lane, bitwise; the background is refused when it is
%   not an shSeries, does not reach the basis' degree, or lacks an epoch
%   the observations or the output grid need.
tsObs = wp7Series(6, 30, 160);
tsm = wp7Series(6, 120, 161);
bgS = wp7Series(6, 30, 162);
B = tsObs.regionalBasis(@(la, lo) double(la > 50));
[a1, o1] = tsObs.regionalKalman(B, ModelSeries = tsm, Background = bgS);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, Background = bgS);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with Background is not the lane');
verifyTrue(testCase, o1.background);
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    Background = 5), 'shLowLevel:regionalKalman:badBackground');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    Background = bgS.truncate(5)), 'shLowLevel:regionalKalman:badBackground');
short = shSeries(bgS.Cs(:, :, 1:10), Ss = bgS.Ss(:, :, 1:10), ...
    Epochs = bgS.epochs(1:10));
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    Background = short), 'shLowLevel:regionalKalman:badBackground');
end

function testRegionalNEQLgdIDs(testCase)
%TESTREGIONALNEQLGDIDS Every identifier kind "lgd" can raise, each driven
%   by the guard it names: a missing orbit, orbits or a mask that do not fit
%   the data, a covariance of the wrong size, an operator of the wrong kind
%   or returning the wrong size, and a mask that leaves nothing.
idx = shLowLevel.shIndex(8);
B = shLowLevel.regionalBasis(idx, @(la, lo) double(la > 60));
R = 6378136.3;
th = linspace(0.9, 1.3, 20)';
rA = (R + 490e3) * [cos(th), zeros(20, 1), sin(th)];
rB = (R + 490e3) * [cos(th + 0.03), zeros(20, 1), sin(th + 0.03)];
y = zeros(20, 1);
base = {"Values", y, "PositionA", rA, "PositionB", rB};
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", Values = y, ...
    PositionA = rA, Cov = 1), 'shLowLevel:regionalNEQ:missingInput');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", Values = y, ...
    PositionA = rA(1:19, :), PositionB = rB, Cov = 1), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = 1, ...
    Valid = true(19, 1)), 'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = ones(19, 1)), ...
    'shLowLevel:regionalNEQ:sizeMismatch');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = 1, ...
    Operator = eye(19)), 'shLowLevel:regionalNEQ:badOperator');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = 1, ...
    Operator = @(Z) Z(1:19, :)), 'shLowLevel:regionalNEQ:badOperator');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = 1, ...
    Valid = false(20, 1)), 'shLowLevel:regionalNEQ:noObservations');
[rec, info] = shLowLevel.regionalNEQ(B, "lgd", base{:}, Cov = 1);
verifyEqual(testCase, rec.nobs, 20);
verifyEqual(testCase, info.kept, true(20, 1));
end

function testRegionalKalmanQScaleRouteAndIDs(testCase)
%TESTREGIONALKALMANQSCALEROUTEANDIDS ts.regionalKalman forwards QBlocks,
%   a QScale per block and EstimateQScale to the lane - bitwise - and the
%   new identifiers are driven by the guards they name: block labels that
%   do not fit the basis, a block left empty, a QScale of the wrong length;
%   and buildCondFun refuses a basis on another index.
tsObs = wp7Series(6, 30, 152);
tsm = wp7Series(6, 120, 153);
B = tsObs.regionalBasis(@(la, lo) double(la > 50));
K = B.K;
blocks = 1 + double((1:K)' > K / 2);
opt = {"QBlocks", blocks, "QScale", [2; 0.5], "Climatology", false};
[a1, o1] = tsObs.regionalKalman(B, opt{:}, ModelSeries = tsm);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, opt{:}, ModelSeries = tsm);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with QBlocks is not the lane');
[a1, o1] = tsObs.regionalKalman(B, ModelSeries = tsm, EstimateQScale = true, ...
    Climatology = false);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    EstimateQScale = true, Climatology = false);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with EstimateQScale is not the lane');
verifyTrue(testCase, o1.qEstimate.estimated);
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    QBlocks = ones(K - 1, 1)), 'shLowLevel:regionalKalman:badQBlocks');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    QBlocks = 2 * ones(K, 1)), 'shLowLevel:regionalKalman:badQBlocks');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    QBlocks = 1.5 * ones(K, 1)), 'shLowLevel:regionalKalman:badQBlocks');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    QBlocks = blocks, QScale = [1; 2; 3]), 'shLowLevel:regionalKalman:badQBlocks');
kn = -0.3 * ones(7, 1);
verifyError(testCase, @() shLowLevel.buildCondFun(shLowLevel.shIndex(5), kn = kn, ...
    Basis = B), 'shLowLevel:buildCondFun:badBasis');
verifyError(testCase, @() shLowLevel.buildCondFun(shLowLevel.shIndex(6), kn = kn, ...
    Basis = struct('T', 1)), 'shLowLevel:buildCondFun:badBasis');
end

function testMaternCovarianceRouteAndIDs(testCase)
%TESTMATERNCOVARIANCEROUTEANDIDS WP9 9g: ts.maternCovariance is the lane
%   on shLowLevel.shIndex(ts.nmax) with the series' GM and R - bitwise -
%   ts.regionalKalman forwards ProcessCov and StartCov - bitwise - and
%   every new identifier is driven by the guard it names.
tsObs = wp7Series(6, 30, 154);
tsm = wp7Series(6, 120, 155);
idx = shLowLevel.shIndex(6);
kn = -0.3 ./ (1 + (0:6)');
rho = @(la, lo) 2000 + 1000 * (la > 0);
[C1, i1] = tsObs.maternCovariance(PracticalRangeKm = rho, Sigma = 0.02, kn = kn);
[C2, i2] = shLowLevel.maternCovariance(idx, PracticalRangeKm = rho, Sigma = 0.02, ...
    kn = kn, GM = tsObs.GM, R = tsObs.R);
verifyTrue(testCase, isequal(C1, C2) && isequaln(i1, i2), ...
    'ts.maternCovariance is not the lane');
verifyEqual(testCase, i1.units, "ewh-stokes");
B = tsObs.regionalBasis(@(la, lo) double(la > 50));
opt = {"ProcessCov", C1, "StartCov", C1, "Climatology", false};
[a1, o1] = tsObs.regionalKalman(B, opt{:}, ModelSeries = tsm);
[a2, o2] = shLowLevel.regionalKalman(tsObs, B, opt{:}, ModelSeries = tsm);
verifyTrue(testCase, isequaln(a1, a2) && isequaln(o1, o2), ...
    'ts.regionalKalman with ProcessCov is not the lane');
verifyTrue(testCase, o1.processCov && o1.startCov);
verifyError(testCase, @() shLowLevel.maternCovariance(idx), ...
    'shLowLevel:maternCovariance:badRange');
verifyError(testCase, @() shLowLevel.maternCovariance(idx, ...
    PracticalRangeKm = @(la, lo) -1 + 0 * la), 'shLowLevel:maternCovariance:badRange');
verifyError(testCase, @() shLowLevel.maternCovariance(idx, ...
    PracticalRangeKm = @(la, lo) 1000), 'shLowLevel:maternCovariance:badRange');
verifyError(testCase, @() shLowLevel.maternCovariance(idx, PracticalRangeKm = 1000, ...
    Sigma = 0), 'shLowLevel:maternCovariance:badSigma');
verifyError(testCase, @() shLowLevel.maternCovariance(idx, PracticalRangeKm = 1000, ...
    Sigma = @(la, lo) NaN(size(la))), 'shLowLevel:maternCovariance:badSigma');
verifyError(testCase, @() shLowLevel.maternCovariance(idx, PracticalRangeKm = 1000, ...
    MaxMemGB = 1e-6), 'shLowLevel:maternCovariance:tooLarge');
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    ProcessCov = C1(1:end - 1, 1:end - 1)), 'shLowLevel:regionalKalman:badPrior');
Cn = C1;
Cn(1, 1) = NaN;
verifyError(testCase, @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    StartCov = Cn), 'shLowLevel:regionalKalman:badPrior');
end

function testApplyDDKRefusesAnUnknownBlockType(testCase)
%TESTAPPLYDDKREFUSESANUNKNOWNBLOCKTYPE v5.23.1: a block whose cs is not
%   0 or 1 is refused. A W saved from designFilter before v5.23.1 carries
%   'c'/'s', which used to send every block down the S branch silently.
W = struct('nmax', 2, 'name', 'old', 'blocks', ...
    struct('m', 0, 'cs', 'c', 'n', 2, 'M', 0.5));
verifyError(testCase, @() shLowLevel.applyDDK(zeros(3), zeros(3), W), ...
    'shLowLevel:applyDDK:badBlock');
end

function testStandardChainDropsAnEpochInAnInteriorGap(testCase)
%TESTSTANDARDCHAINDROPSANEPOCHINANINTERIORGAP v5.23.4: OnMissing = "drop"
%   drops an epoch no record reaches within Tolerance, also inside a
%   table's range. TN-13 has no record for the 2017-07..2018-05 gap, so a
%   2017-12 month used to pass the range check and stop the chain in
%   addDegree1 with epochNotInTable.
dd = shxTestDataDir();
fol = tempname; mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
g = shCoefficients.read(fullfile(dd, 'ITSG-Grace2018_n60_2008-04.gfc'));
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'), Sidecar = false);
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2017-12.gfc'), Sidecar = false);
tn13 = fullfile(dd, 'TN-13_GEOC_CSR_RL06.3.txt');
[ts, rep] = shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1File = tn13, Filter = "none", Quiet = true);
verifyEqual(testCase, ts.nEpochs, 1, 'the gap month must be dropped');
verifyLessThan(testCase, ts.epochs, 2009);
verifyTrue(testCase, any(contains(rep.steps, "without a TN-13 record")));
verifyError(testCase, @() shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1File = tn13, Filter = "none", OnMissing = "error", ...
    Quiet = true), 'shLowLevel:standardChain:uncoveredEpochs');
end

function testStandardChainSubtractsTheReference(testCase)
%TESTSTANDARDCHAINSUBTRACTSTHEREFERENCE v6.4.0: Reference = a static field
%   turns the series into the anomaly month - static, after the corrections
%   and before the filter. Oracle: the chain without Reference minus the
%   field brought to the series' nmax, GM and R by toReference (whose
%   rescale is the Python-validated rescaleGMR), bitwise - the same two
%   operations in the same order. The field itself as its own Reference
%   leaves zero to the rounding of one rescale (4 eps of |C20|).
dd = shxTestDataDir();
fol = tempname; mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
g = shCoefficients.read(fullfile(dd, 'ITSG-Grace2018_n60_2008-04.gfc'));
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'), Sidecar = false);
ref = g.toReference(GM = 1.000001 * g.GM, R = g.R + 10);
ws = warning('off', 'shLowLevel:standardChain:tideSystemUnknown');
cw = onCleanup(@() warning(ws)); %#ok<NASGU>
[a, rep] = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = "none", Reference = ref, Quiet = true);
b = shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = "none", Quiet = true);
r = ref.truncate(b.nmax).toReference(GM = b.GM, R = b.R);
verifyEqual(testCase, a.Cs, b.Cs - r.C);
verifyEqual(testCase, a.Ss, b.Ss - r.S);
verifyTrue(testCase, any(startsWith(rep.steps, "reference subtracted")));
verifyLessThanOrEqual(testCase, max(abs(a.Cs(:))), 4 * eps(abs(g.C(3, 1))));
% a file path is read with shCoefficients.read (a .gfct: its offset); the
% written file holds the digits the ICGEM writer keeps, so the oracle is the
% field read back, not ref itself
p = fullfile(fol, 'reference.gfc');
ref.write(p, Sidecar = false);
c = shLowLevel.standardChain(fol, Pattern = "ITSG*.gfc", TN14 = false, ...
    Degree1 = "none", Filter = "none", Reference = p, Quiet = true);
rr = shCoefficients.read(p).truncate(b.nmax).toReference(GM = b.GM, R = b.R);
verifyEqual(testCase, c.Cs, b.Cs - rr.C);
end

function testStandardChainRefusesAReferenceItCannotUse(testCase)
%TESTSTANDARDCHAINREFUSESAREFERENCEITCANNOTUSE v6.4.0: every Reference
%   identifier from its cause - a missing file, a number, a field of lower
%   degree than the series, two declared tide systems that differ - and the
%   warning when one side declares none.
dd = shxTestDataDir();
fol = tempname; mkdir(fol);
cl = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
g = shCoefficients.read(fullfile(dd, 'ITSG-Grace2018_n60_2008-04.gfc'));
g.write(fullfile(fol, 'ITSG-Grace2018_n60_2008-04.gfc'), Sidecar = false);
run = @(ref) shLowLevel.standardChain(fol, TN14 = false, Degree1 = "none", ...
    Filter = "none", Reference = ref, Quiet = true);
verifyError(testCase, @() run(fullfile(fol, 'absent.gfc')), ...
    'shLowLevel:standardChain:noReference');
verifyError(testCase, @() run(5), 'shLowLevel:standardChain:badReference');
verifyError(testCase, @() run(g.truncate(30)), 'shLowLevel:standardChain:badReference');
own = g.tideSystem;
if own == "unknown"
    verifyWarning(testCase, @() run(g), 'shLowLevel:standardChain:tideSystemUnknown');
else
    other = "tide_free";
    if own == other, other = "zero_tide"; end
    h = shCoefficients(g.C, g.S, GM = g.GM, R = g.R, TideSystem = other);
    verifyError(testCase, @() run(h), 'shLowLevel:standardChain:tideSystem');
    h = shCoefficients(g.C, g.S, GM = g.GM, R = g.R);
    verifyWarning(testCase, @() run(h), 'shLowLevel:standardChain:tideSystemUnknown');
end
end

function testEstimateDegree1UsesTheSeriesRadius(testCase)
%TESTESTIMATEDEGREE1USESTHESERIESRADIUS v5.23.4: the degree-1 basis takes
%   the series' R, as the synthesis of the observations does. The EWH
%   kernel is linear in R, so the same coefficients on another radius
%   must give the same estimate; with the fixed 6378136.3 in the basis
%   they came back scaled by the ratio of the radii.
lat = -89:4:89;
lon = 0:4:356;
[LO, LA] = meshgrid(lon, lat);
ocean = ~(((LA > 10) & (LA < 70) & (LO > 250) & (LO < 350)) | ...
          ((LA > -40) & (LA < 30) & (LO > 10) & (LO < 60)));
kn = [0; 0.021; -0.3054; -0.1960; zeros(17, 1)];
t1 = wp7Series(12, 2, 103);
t2 = shSeries(t1.Cs, Ss = t1.Ss, Epochs = t1.epochs, R = 1.01 * t1.R);
ws = warning('off', 'shLowLevel:estimateDegree1:noOceanModel');
cw = onCleanup(@() warning(ws));
d1 = shLowLevel.estimateDegree1(t1, ocean, kn = kn, LatDeg = lat, ...
    LonDeg = lon, Nmax = 12);
d2 = shLowLevel.estimateDegree1(t2, ocean, kn = kn, LatDeg = lat, ...
    LonDeg = lon, Nmax = 12);
% rounding of the two syntheses and solves only; the bug was a factor 1.01
verifyEqual(testCase, [d2.C10, d2.C11, d2.S11], [d1.C10, d1.C11, d1.S11], ...
    'RelTol', 1e-10);
end

function testSynthesisRefusesAnUnknownMethod(testCase)
%TESTSYNTHESISREFUSESANUNKNOWNMETHOD v5.23.4: a Method other than "auto",
%   "direct" or "fft" ran the direct path silently.
C = zeros(3); S = zeros(3);
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, 1, 1, 0, [0 10 50], ...
    'Method', 'fast'), 'shLowLevel:shSynthesis:badMethod');
% any case of a valid value still works
g = shLowLevel.shSynthesis(C, S, 1, 1, 0, [0 10 50], 'Method', 'DIRECT');
verifyEqual(testCase, size(g), [1 3]);
end

function testPlotSHSpectrumOverlaysAStructArray(testCase)
%TESTPLOTSHSPECTRUMOVERLAYSASTRUCTARRAY v5.23.4: a struct array of
%   spectra is overlaid like a cell array; it was wrapped as one cell and
%   failed.
fig = figure('Visible', 'off');
cleanup = onCleanup(@() close(fig)); %#ok<NASGU>
rng(48);
L = 10; n1 = L + 1;
C = tril(randn(n1)) * 1e-9; S = tril(randn(n1), -1) * 1e-9; S(:, 1) = 0;
sd = shLowLevel.shDegreeRMS(C, S);
axA = subplot(1, 2, 1, 'Parent', fig);
axB = subplot(1, 2, 2, 'Parent', fig);
shLowLevel.plotSHSpectrum({sd, sd}, 'Ax', axA);
shLowLevel.plotSHSpectrum([sd, sd], 'Ax', axB);
verifyEqual(testCase, numel(findobj(axB, 'Type', 'line')), ...
    numel(findobj(axA, 'Type', 'line')));
end

function testDemoEmptyOutDirIsATempFolder(testCase)
%TESTDEMOEMPTYOUTDIRISATEMPFOLDER v5.23.4: OutDir = "" writes the D16
%   exports into a fresh folder under tempdir; it reached fullfile as ''
%   and wrote them into the current folder.
here = pwd;
tmp = tempname; mkdir(tmp);
cd(tmp);
% one cleanup, in this order: Windows cannot remove the current folder
cl = onCleanup(@() leaveAndRemove(here, tmp)); %#ok<NASGU>
% the outcome of the export itself is not this test's subject (D16 also
% writes a video, which needs a codec); only where it writes is
ws = warning('off', 'shAnalysis:demo:casesFailed');
cw = onCleanup(@() warning(ws)); %#ok<NASGU>
evalc('demo_shAnalysis("D16", Visible = false, OutDir = "");');
close all hidden;
verifyEmpty(testCase, dir(fullfile(tmp, 'shx_demo_*')), ...
    'OutDir = "" wrote into the current folder');
end

function leaveAndRemove(here, tmp)
%LEAVEANDREMOVE Return to HERE, then remove TMP.
cd(here);
rmIfFolder(tmp);
end

% ------------------------------------- v5.24.2: DRIVEN, the second batch
% The rest of tools/undriven_ids.txt, written in five disjoint groups
% (file readers, chains, fetchers, numerical lanes, writers and plots).
% Every call was checked against the guards that run before its raise
% site; the identifiers that no offline test can reach stay in the
% backlog with their reason.

% ------------------------------------------------ DRIVEN: group A (file readers)
function testDrivenGuardsOfReadDDK(testCase)
%TESTDRIVENGUARDSOFREADDDK Every readDDK guard no other test reaches.
%   Each input passes the guards before its target and fails exactly that
%   one: a missing .mat, a MAT file holding no variables (a bare v5 header,
%   written byte by byte so no SAVE behaviour is assumed), a struct without
%   nmax/blocks, a numeric source, an ASCII block with a short row, an
%   ASCII file of comments only, and a binary whose endian marker passes
%   isWbdBinary but whose matrix type is not block-diagonal.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>

verifyError(testCase, @() shLowLevel.readDDK(fullfile(d, 'nope.mat')), ...
    'shLowLevel:readDDK:fileNotFound');

fM = fullfile(d, 'empty.mat');          % 128-byte v5 header, no data elements
fid = fopen(fM, 'w', 'ieee-le');
fwrite(fid, sprintf('%-116s', 'MATLAB 5.0 MAT-file, written by testDrivenGuardsOfReadDDK'), 'char');
fwrite(fid, zeros(1, 8), 'uint8');      % no subsystem data
fwrite(fid, 256, 'uint16');             % version 0x0100
fwrite(fid, 'IM', 'char');              % little-endian indicator
fclose(fid);
verifyEmpty(testCase, whos('-file', fM), 'fixture must hold no variables');
verifyError(testCase, @() shLowLevel.readDDK(fM), 'shLowLevel:readDDK:emptyMat');

verifyError(testCase, @() shLowLevel.readDDK(struct('a', 1)), ...
    'shLowLevel:readDDK:badContainer');
verifyError(testCase, @() shLowLevel.readDDK(42), 'shLowLevel:readDDK:badSource');

fR = fullfile(d, 'shortrow.txt');       % block of 2 degrees, row 2 has 1 value
drvAWriteText(fR, sprintf('block 0 0 2 3\n1 2\n3\n'));
verifyError(testCase, @() shLowLevel.readDDK(fR), 'shLowLevel:readDDK:badMatrixRow');

fN = fullfile(d, 'comments.txt');       % only comments: no blocks
drvAWriteText(fN, sprintf('# nothing here\n# still nothing\n'));
verifyError(testCase, @() shLowLevel.readDDK(fN), 'shLowLevel:readDDK:noData');

fB = fullfile(d, 'notbd.bin');          % marker "BI", version 2.1, type FULL
fid = fopen(fB, 'w', 'ieee-le');
fwrite(fid, 'BI', 'char');              % uint16 18754 little-endian
fwrite(fid, 'xx2.1 ', 'char');          % version(5:8) = '2.1 '
fwrite(fid, 'FULLxxxx', 'char');        % matrix type: not BD*
fwrite(fid, repmat(' ', 1, 80), 'char');% description
fwrite(fid, zeros(1, 6), 'uint32');     % nints ndbls nval1 nval2, pval1 x2
fclose(fid);
verifyError(testCase, @() shLowLevel.readDDK(fB), 'shLowLevel:readDDK:badBinary');
end

function testDrivenGuardsOfReadSINEX(testCase)
%TESTDRIVENGUARDSOFREADSINEX Every readSINEX guard no other test reaches.
%   Synthetic SINEX files in the layout testSINEXCovaRoundTrip uses: a
%   CORR matrix block, an estimate line without CN/SN and one without an
%   order, a matrix line of two numbers, a non-positive-definite NEQ asked
%   for as a covariance, an Index naming a coefficient the file lacks, and
%   the streaming reader on a file with no estimate block.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
head = sprintf('%%=SNX 2.02\n+SOLUTION/ESTIMATE\n');
good = sprintf('  1 CN 2 0 X A 1 -4.84e-04 1.0e-11\n');
endE = sprintf('-SOLUTION/ESTIMATE\n');

f = fullfile(d, 'corr.snx');
drvAWriteText(f, [head good endE sprintf('+SOLUTION/MATRIX_ESTIMATE L CORR\n 1 1 1.0\n')]);
verifyError(testCase, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:badMatrixType');

f = fullfile(d, 'nocn.snx');            % no CN/SN token
drvAWriteText(f, [head sprintf('  1 XX 2 0 X A 1 1.0 1.0\n') endE]);
verifyError(testCase, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:badEstimateLine');
f = fullfile(d, 'noorder.snx');         % CN with a degree but no order
drvAWriteText(f, [head sprintf('  1 CN 2 X\n') endE]);
verifyError(testCase, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:badEstimateLine');

f = fullfile(d, 'shortmat.snx');        % matrix line with two numbers only
drvAWriteText(f, [head good endE sprintf('+SOLUTION/NORMAL_EQUATION_MATRIX U\n 1 1\n')]);
verifyError(testCase, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:badMatrixLine');

f = fullfile(d, 'neqneg.snx');          % 1x1 NEQ of -1: chol refuses
drvAWriteText(f, [head good endE sprintf('+SOLUTION/NORMAL_EQUATION_MATRIX U\n 1 1 -1.0\n')]);
verifyError(testCase, @() shLowLevel.readSINEX(f, Output = "covariance"), ...
    'shLowLevel:readSINEX:neqNotPD');

f = fullfile(d, 'one.snx');             % C20 only; the Idx asks for C30
drvAWriteText(f, [head good endE]);
idx = struct('n', 3, 'm', 0, 'cs', 0, 'P', 1);
verifyError(testCase, @() shLowLevel.readSINEX(f, Idx = idx), ...
    'shLowLevel:readSINEX:missingParam');

f = fullfile(d, 'noest.snx');           % streaming reader, no estimate block
drvAWriteText(f, sprintf('%%=SNX 2.02\n+SOME/BLOCK\n-SOME/BLOCK\n%%ENDSNX\n'));
verifyError(testCase, @() shLowLevel.readSINEX(f, Only = "estimate"), ...
    'shLowLevel:readSINEX:noEstimates');
end

function testDrivenGuardsOfReadMascon(testCase)
%TESTDRIVENGUARDSOFREADMASCON Every readMascon guard no other test reaches.
%   Small netCDF files written with nccreate/ncwrite, as
%   testMasconRoundTrip does: no EWH variable; a time variable without
%   units; and an EWH variable whose dimensions carry no lat/lon/time
%   names, once square (cannot be oriented) and once matching neither
%   lat x lon nor lon x lat.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.readMascon(fullfile(d, 'nope.nc')), ...
    'shLowLevel:readMascon:fileNotFound');

f = fullfile(d, 'noewh.nc');            % lat/lon/time, no EWH candidate
drvAWriteAxes(f, [1; 2], [10; 20], 100, "days since 2002-01-01");
verifyError(testCase, @() shLowLevel.readMascon(f), 'shLowLevel:readMascon:unknownLayout');

f = fullfile(d, 'nounits.nc');          % time carries no units attribute
drvAWriteAxes(f, [1; 2], [10; 20; 30], 100, "");
nccreate(f, 'lwe_thickness', 'Dimensions', {'lat', 2, 'lon', 3, 'time', 1});
ncwrite(f, 'lwe_thickness', zeros(2, 3));
verifyError(testCase, @() shLowLevel.readMascon(f), 'shLowLevel:readMascon:noTimeUnits');

f = fullfile(d, 'square.nc');           % 2 lat = 2 lon, unnamed EWH dims
drvAWriteAxes(f, [1; 2], [10; 20], 100, "days since 2002-01-01");
nccreate(f, 'lwe_thickness', 'Dimensions', {'i', 2, 'j', 2, 'k', 1});
ncwrite(f, 'lwe_thickness', zeros(2, 2));
verifyError(testCase, @() shLowLevel.readMascon(f), 'shLowLevel:readMascon:ambiguousShape');

f = fullfile(d, 'badshape.nc');         % 2 lat, 3 lon, EWH 4 x 5
drvAWriteAxes(f, [1; 2], [10; 20; 30], 100, "days since 2002-01-01");
nccreate(f, 'lwe_thickness', 'Dimensions', {'i', 4, 'j', 5, 'k', 1});
ncwrite(f, 'lwe_thickness', zeros(4, 5));
verifyError(testCase, @() shLowLevel.readMascon(f), 'shLowLevel:readMascon:badShape');
end

function testDrivenGuardsOfTextReaders(testCase)
%TESTDRIVENGUARDSOFTEXTREADERS readLoveNumbers, readSHM, readTN13, readTN14.
%   Love numbers: a missing file, InFrame without OutFrame, no numeric
%   rows and rows of two widths, all three badColumns sites (Columns too
%   long, Columns without k, a non-integer degree) and both needsDegree1
%   sites (no degree 1; CE>CF on a table without h and l). SHM: a header
%   with no records, field and rate records mixed, and a record short of
%   its six numbers (textscan's shape check sends it to the line parser).
%   TN-13: a short GRCOF2 line and a degree-2 line; TN-14: no 10-column
%   rows.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>

% ---- readLoveNumbers
verifyError(testCase, @() shLowLevel.readLoveNumbers(fullfile(d, 'nope.txt')), ...
    'shLowLevel:readLoveNumbers:fileNotFound');
fK = fullfile(d, 'kn.txt');             % 2-column [n kn] with degree 1
drvAWriteText(fK, sprintf('0 0.000\n1 0.021\n2 -0.303\n'));
verifyError(testCase, @() shLowLevel.readLoveNumbers(fK, InFrame = "CE"), ...
    'shLowLevel:readLoveNumbers:badFrame');
f = fullfile(d, 'comments.txt');
drvAWriteText(f, sprintf('%% header only\n# nothing numeric\n'));
verifyError(testCase, @() shLowLevel.readLoveNumbers(f), 'shLowLevel:readLoveNumbers:noData');
f = fullfile(d, 'ragged.txt');          % 2 then 3 columns
drvAWriteText(f, sprintf('0 0.0\n1 0.1 0.2\n'));
verifyError(testCase, @() shLowLevel.readLoveNumbers(f), 'shLowLevel:readLoveNumbers:noData');
verifyError(testCase, @() shLowLevel.readLoveNumbers(fK, Columns = "n k h"), ...
    'shLowLevel:readLoveNumbers:badColumns');   % 3 names, 2 columns
verifyError(testCase, @() shLowLevel.readLoveNumbers(fK, Columns = "n h"), ...
    'shLowLevel:readLoveNumbers:badColumns');   % no k column
f = fullfile(d, 'fracdeg.txt');
drvAWriteText(f, sprintf('0.5 0.1\n1 0.2\n'));
verifyError(testCase, @() shLowLevel.readLoveNumbers(f), ...
    'shLowLevel:readLoveNumbers:badColumns');   % non-integer degree
f = fullfile(d, 'nodeg1.txt');
drvAWriteText(f, sprintf('0 0.000\n2 -0.303\n'));
verifyError(testCase, @() shLowLevel.readLoveNumbers(f, InFrame = "CE", ...
    OutFrame = "CM"), 'shLowLevel:readLoveNumbers:needsDegree1');
verifyError(testCase, @() shLowLevel.readLoveNumbers(fK, InFrame = "CE", ...
    OutFrame = "CF"), 'shLowLevel:readLoveNumbers:needsDegree1');   % needHL

% ---- readSHM
hdr = sprintf('# shm\n# End of YAML header\n');
f = fullfile(d, 'norec.shm');
drvAWriteText(f, hdr);
verifyError(testCase, @() shLowLevel.readSHM(f), 'shLowLevel:readSHM:noRecords');
f = fullfile(d, 'mixed.shm');
drvAWriteText(f, [hdr sprintf('GRCOF2 0 0 1.0 0.0 0.0 0.0\nGRDOTA 2 0 1.0e-11 0.0\n')]);
verifyError(testCase, @() shLowLevel.readSHM(f), 'shLowLevel:readSHM:mixedKinds');
f = fullfile(d, 'short.shm');           % 3 of 6 numbers -> parseByLine refuses
drvAWriteText(f, [hdr sprintf('GRCOF2 0 0 1.0 0.0 0.0 0.0\nGRCOF2 2 0 1.0\n')]);
verifyError(testCase, @() shLowLevel.readSHM(f), 'shLowLevel:readSHM:badRecord');

% ---- readTN13 / readTN14
f = fullfile(d, 'tn13short.txt');
drvAWriteText(f, sprintf('HEADER\nGRCOF2    1    0  1.2e-10\n'));
verifyError(testCase, @() shLowLevel.readTN13(f), 'shLowLevel:readTN13:badLine');
f = fullfile(d, 'tn13deg2.txt');
drvAWriteText(f, sprintf(['HEADER\nGRCOF2    2    0  1.2e-10  0.0      3.0e-11  ' ...
    '0.0      20080401.0000 20080430.2359\n']));
verifyError(testCase, @() shLowLevel.readTN13(f), 'shLowLevel:readTN13:badDegree');
f = fullfile(d, 'tn14.txt');
drvAWriteText(f, sprintf('PRODUCT: TN-14\n1 2 3\n'));
verifyError(testCase, @() shLowLevel.readTN14(f), 'shLowLevel:readTN14:noData');
end

function drvAWriteText(f, txt)
% write TXT verbatim (no format interpretation of % in it)
fid = fopen(f, 'w');
fprintf(fid, '%s', txt);
fclose(fid);
end

function drvAWriteAxes(f, lat, lon, tt, tUnits)
% netCDF file with lat/lon/time variables; time units only if non-empty
nccreate(f, 'lat', 'Dimensions', {'lat', numel(lat)});
nccreate(f, 'lon', 'Dimensions', {'lon', numel(lon)});
nccreate(f, 'time', 'Dimensions', {'time', numel(tt)});
ncwrite(f, 'lat', lat); ncwrite(f, 'lon', lon); ncwrite(f, 'time', tt);
if strlength(tUnits) > 0
    ncwriteatt(f, 'time', 'units', char(tUnits));
end
end

function testDrivenGuardsOfChainArguments(testCase)
%TESTDRIVENGUARDSOFCHAINARGUMENTS DRIVEN, group B: the argument guards of
%   the in-memory lanes - compareSeries, estimateDegree1, hydroExtremeIndex,
%   leakageCorrect and kalmanChain in solution mode. Each input passes every
%   earlier guard and fails exactly the one named; kalmanChain estimates its
%   process model from ModelSeries before it looks at the observations, so
%   every kalmanChain call here carries a model that estimates cleanly.
ts12 = wp7Series(3, 12, 81);
% Basin given without the Idx it is expanded in (12 common epochs pass)
verifyError(testCase, @() shLowLevel.compareSeries({ts12, ts12}, ...
    Basin = ones(5, 1)), 'shLowLevel:compareSeries:basinNeedsIdx');
ts3 = wp7Series(3, 3, 82);
ocean = @(la, lo) la < 0;
% default grid is 90 x 180: a 2-D model of another size, then a 3-D one
% with the wrong epoch count, reach the two raise sites of badModel
verifyError(testCase, @() shLowLevel.estimateDegree1(ts3, ocean, ...
    kn = zeros(4, 1), OceanModel = zeros(2, 2)), ...
    'shLowLevel:estimateDegree1:badModel');
verifyError(testCase, @() shLowLevel.estimateDegree1(ts3, ocean, ...
    kn = zeros(4, 1), OceanModel = zeros(90, 180, 2)), ...
    'shLowLevel:estimateDegree1:badModel');
% kn holds degree 0 only: degree1Basis asserts before the noOceanModel warning
verifyError(testCase, @() shLowLevel.estimateDegree1(ts3, @(la, lo) true(size(la)), ...
    kn = 0, LatDeg = [-10 10], LonDeg = [0 180]), ...
    'shLowLevel:estimateDegree1:shortLoveNumbers');
ep = 2005 + ((1:24)' - 0.5) / 12;
verifyError(testCase, @() shLowLevel.hydroExtremeIndex(randn(2, 24), ep, ...
    Method = "StorageDeficit", PrecipGrid = ones(3, 24)), ...
    'shLowLevel:hydroExtremeIndex:badPrecip');               % 3 cells vs 2
verifyError(testCase, @() shLowLevel.leakageCorrect(zeros(7, 12), ...
    linspace(-80, 80, 7), 0:30:330, ResidualRegion = true(2, 2), Quiet = true), ...
    'shLowLevel:leakageCorrect:badResidualRegion');
tsModel = wp7Series(3, 36, 72);
verifyError(testCase, @() shLowLevel.kalmanChain(5, ModelSeries = tsModel), ...
    'shLowLevel:kalmanChain:badInput');
verifyError(testCase, @() shLowLevel.kalmanChain(wp7Series(4, 36, 71), ...
    ModelSeries = tsModel), 'shLowLevel:kalmanChain:nmaxMismatch');
tsS = wp7Series(3, 36, 71);
noSig = shSeries(tsS.Cs, Ss = tsS.Ss, Epochs = tsS.epochs);   % no formal sigmas
verifyError(testCase, @() shLowLevel.kalmanChain(noSig, ModelSeries = tsModel, ...
    Climatology = false), 'shLowLevel:kalmanChain:noNoise');
end

function testDrivenGuardsOfChainFolders(testCase)
%TESTDRIVENGUARDSOFCHAINFOLDERS DRIVEN, group B: the folder plumbing of
%   kalmanChain (NEQ mode) and standardChain. SINEX files
%   are written in the ITSG layout readSINEX parses (testCorrectness'
%   localWriteTestNEQ), for every coefficient of shIndex(3), so the Index
%   reorder never refuses them first.
tsModel = wp7Series(3, 36, 72);
idx = shLowLevel.shIndex(3);
eDir = tempname; mkdir(eDir); c1 = onCleanup(@() rmIfFolder(eDir)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.kalmanChain(string(eDir), ...
    ModelSeries = tsModel), 'shLowLevel:kalmanChain:noFiles');
est = tempname; mkdir(est); c2 = onCleanup(@() rmIfFolder(est)); %#ok<NASGU>
drvBWriteSnx(fullfile(est, 'e.snx'), idx, false);            % estimate only
verifyError(testCase, @() shLowLevel.kalmanChain(string(est), ...
    ModelSeries = tsModel), 'shLowLevel:kalmanChain:notNEQ');
dA = tempname; mkdir(dA); c3 = onCleanup(@() rmIfFolder(dA)); %#ok<NASGU>
dB = tempname; mkdir(dB); c4 = onCleanup(@() rmIfFolder(dB)); %#ok<NASGU>
drvBWriteSnx(fullfile(dA, 'a.snx'), idx, true);
drvBWriteSnx(fullfile(dB, 'b.snx'), idx, true);
verifyError(testCase, @() shLowLevel.kalmanChain([string(dA), string(dB)], ...
    ModelSeries = tsModel, NeqWeights = [1; 2; 3]), ...
    'shLowLevel:kalmanChain:badNeqWeights');                 % 3 weights, 2 centers
fol = drvBGsmFolder("2005001-2005031", strings(0, 1), 83);
c5 = onCleanup(@() rmIfFolder(fol)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1File = "no/such/tn13.txt", Quiet = true), ...
    'shLowLevel:standardChain:noTN13');
verifyError(testCase, @() shLowLevel.standardChain(fol, TN14 = false, ...
    Degree1 = "none", GIA = 5, Filter = "none", Quiet = true), ...
    'shLowLevel:standardChain:badGIA');
end

function testDrivenGuardsOfGravisChains(testCase)
%TESTDRIVENGUARDSOFGRAVISCHAINS DRIVEN, group B: gravisL2B, twsChain and
%   gravisRegionChain past their series read. Synthetic GSM-2 months of
%   2005, which the correction tables shipped in data/gravis cover. Every
%   twsChain guard sits after a full gravisL2B run; missingDDK looks in
%   dataFolder() too, so the data folder is pointed at an empty temp folder
%   for that call (and the user's preference restored after).
spans = ["2005001-2005031", "2005032-2005059", "2005060-2005090"];
d = drvBGsmFolder(spans, strings(0, 1), 84); c1 = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
kn = zeros(7, 1);
% a fourth file the series reads (ITSG-style _YYYY-MM epoch) but whose name
% gravisL2B's GSM-2 span pattern does not parse: 3 file epochs vs 4
dM = drvBGsmFolder(spans, "GSM-2_TEST_2005-04.gfc", 85);
c2 = onCleanup(@() rmIfFolder(dM)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.gravisL2B(dM, "", Quiet = true), ...
    'shLowLevel:gravisL2B:epochMismatch');
aux = tempname; mkdir(aux); c3 = onCleanup(@() rmIfFolder(aux)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.gravisL2B(d, aux, Quiet = true), ...
    'shLowLevel:gravisL2B:missingAux');                      % empty aux folder
ld = fullfile(aux, 'ld3.dat');
fid = fopen(ld, 'w'); fprintf(fid, '1 2005.0 0\n2 2005.1 0\n'); fclose(fid);
verifyError(testCase, @() shLowLevel.gravisL2B(d, aux, LowDegreeFile = ld, ...
    Quiet = true), 'shLowLevel:gravisL2B:badTable');         % 3 columns < 12
ld12 = fullfile(aux, 'ld12.dat'); gc9 = fullfile(aux, 'gc9.dat');
fid = fopen(ld12, 'w'); fprintf(fid, '%d 1990.0 0 0 0 0 0 0 0 0 0 0\n', 1:2); fclose(fid);
fid = fopen(gc9, 'w'); fprintf(fid, '%d 1990.0 0 0 0 0 0 0 0\n', 1:2); fclose(fid);
verifyError(testCase, @() shLowLevel.gravisL2B(d, aux, LowDegreeFile = ld12, ...
    GeocenterFile = gc9, OnMissing = "error", Quiet = true), ...
    'shLowLevel:gravisL2B:uncovered');                       % tables in 1990
verifyError(testCase, @() shLowLevel.twsChain(d, kn = kn, Filter = "none", ...
    BasinFile = "no_such_basins.json", Quiet = true), ...
    'shLowLevel:twsChain:missingBasins');
verifyError(testCase, @() shLowLevel.twsChain(d, kn = kn, Filter = "none", ...
    Basins = "No Such River", Quiet = true), 'shLowLevel:twsChain:unknownBasin');
% at GridStep 100 the Elbe's box (47..55 N) holds no grid latitude at all
verifyError(testCase, @() shLowLevel.twsChain(d, kn = kn, Filter = "none", ...
    Basins = "Elbe River", GridStep = 100, Quiet = true), ...
    'shLowLevel:twsChain:emptyBasin');
[~, c4] = shxTempDataPool(); %#ok<ASGLU>
ddk = tempname; mkdir(ddk); c6 = onCleanup(@() rmIfFolder(ddk)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.twsChain(d, kn = kn, Filter = "DDK3", ...
    DDKFolder = ddk, Quiet = true), 'shLowLevel:twsChain:missingDDK');
clear c4                                       % restore the data folder now
nb = tempname; mkdir(nb); c7 = onCleanup(@() rmIfFolder(nb)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.greenlandChain(nb, nb, kn = kn, ...
    BasinFile = "no_such_basins.json", Quiet = true), ...
    'shLowLevel:gravisRegionChain:missingBasins');
% a GravIS folder without basins_GIS.json falls back to the shipped copy
% (v5.31.3): the chain gets past the basins and stops at the empty series
verifyError(testCase, @() shLowLevel.greenlandChain(nb, nb, kn = kn, Quiet = true), ...
    'shSeries:read:noFiles');
% the same for twsChain: an aux folder holding the tables but no
% basins_rivbas.json (as a GravIS download has it) reaches the shipped one
ax = tempname; mkdir(ax); c8 = onCleanup(@() rmIfFolder(ax)); %#ok<NASGU>
src = shLowLevel.shippedGravisFolder();
for f = dir(fullfile(src, 'GRAVIS-2B_*'))'
    copyfile(fullfile(src, f.name), ax);
end
out = shLowLevel.twsChain(d, ax, kn = kn, Filter = "none", ...
    Basins = "Elbe River", Quiet = true);
verifyEqual(testCase, out.name, "Elbe River");
% the default noise policy needs an ocean mask; reached after the trend fit
verifyError(testCase, @() shLowLevel.greenlandChain(d, kn = kn, Quiet = true), ...
    'shLowLevel:gravisRegionChain:noOcean');
end

function d = drvBGsmFolder(spans, extraNames, seed)
%DRVBGSMFOLDER A temp folder of synthetic nmax-6 GSM-2 fields, one per
%   span ("YYYYDDD-YYYYDDD"), plus one per extra file name as given.
d = tempname; mkdir(d);
n1 = 7;
rng(seed);
lowS = tril(ones(n1), -1); lowS(:, 1) = 0;
names = ["GSM-2_" + spans(:) + "_TEST.gfc"; extraNames(:)];
for k = 1:numel(names)
    g = shCoefficients(1e-10 * tril(randn(n1)), 1e-10 * lowS .* randn(n1));
    g.write(fullfile(d, names(k)), Sidecar = false);
end
end

function testNeqConvertRefusals(testCase)
%TESTNEQCONVERTREFUSALS DRIVEN: every refusal of shLowLevel.neqConvert
%   (v6.3.0) - a struct that is no readSINEX result, a conversion from a
%   convention the file does not state, a tide system other than tide free
%   or zero tide, and a tide conversion without PermanentTide.
idx = shLowLevel.shIndex(2);
P = idx.P;
snx = struct('n', idx.n(:), 'm', idx.m(:), 'cs', idx.cs(:), ...
    'x', zeros(P, 1), 'sig', ones(P, 1), 'M', eye(P), 'kind', 'NEQ', ...
    'GM', NaN, 'R', NaN, 'tideSystem', "unknown");
verifyError(testCase, @() shLowLevel.neqConvert(rmfield(snx, 'R')), ...
    'shLowLevel:neqConvert:badInput');
verifyError(testCase, @() shLowLevel.neqConvert(snx, R = 6378136.3), ...
    'shLowLevel:neqConvert:unknownSource');
verifyError(testCase, @() shLowLevel.neqConvert(snx, TideSystem = "zero_tide", ...
    PermanentTide = -4.17e-9), 'shLowLevel:neqConvert:unknownSource');
snx.tideSystem = "mean_tide";
verifyError(testCase, @() shLowLevel.neqConvert(snx, TideSystem = "zero_tide", ...
    PermanentTide = -4.17e-9), 'shLowLevel:neqConvert:badTide');
snx.tideSystem = "tide_free";
verifyError(testCase, @() shLowLevel.neqConvert(snx, TideSystem = "zero_tide"), ...
    'shLowLevel:neqConvert:noPermanentTide');
end

function drvBWriteSnx(fn, idx, withNeq)
%DRVBWRITESNX ITSG-layout SINEX holding every coefficient of IDX in
%   SOLUTION/ESTIMATE; with WITHNEQ, also a unit normal-equation matrix.
tp = ["CN", "SN"];
fid = fopen(fn, 'w');
fprintf(fid, '%%=SNX 2.02 TUG 18:300:38958 TUG 08:092:00000 08:122:00000 C 00000 2\n');
fprintf(fid, '+SOLUTION/ESTIMATE\n');
for r = 1:idx.P
    fprintf(fid, '%6d %s %8d -- %4d 08:107:00000 ---- 2 %20.14e 1.0e-12\n', ...
        r, tp(idx.cs(r) + 1), idx.n(r), idx.m(r), 1e-10);
end
fprintf(fid, '-SOLUTION/ESTIMATE\n');
if withNeq
    fprintf(fid, '+SOLUTION/NORMAL_EQUATION_MATRIX U\n');
    for r = 1:idx.P
        fprintf(fid, '%d  %d  %.14e\n', r, r, 1);
    end
    fprintf(fid, '-SOLUTION/NORMAL_EQUATION_MATRIX U\n');
end
fclose(fid);
end

function testDrivenGuardsOfTutorials(testCase)
%TESTDRIVENGUARDSOFTUTORIALS DRIVEN, group C: makeTutorials refuses a
%   tutorial path it cannot open (a folder sits where the .m goes). The
%   name comes from a first run with Convert = false. The noConverter
%   warning is not driven here: on A8 the converter wrote its .mlx even
%   with a folder at the target (5.27.3, first CI run).
d = tempname;
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
out = shLowLevel.makeTutorials(Dest = string(d), Cases = "D01", ...
    Convert = false, Quiet = true);
fm = char(out.files(1));
delete(fm); mkdir(fm);                       % fopen(folder, 'w') returns -1
verifyError(testCase, @() shLowLevel.makeTutorials(Dest = string(d), ...
    Cases = "D01", Convert = false, Quiet = true), ...
    'shLowLevel:makeTutorials:cannotWrite');
end

function drvCTwoOut(fh)
%DRVCTWOOUT Call FH with two outputs (fetchLoveNumbers parses info.parsed
%   only when nargout > 1); verifyError calls its handle with none.
[~, ~] = fh();
end

function drvCWriteFile(path, txt)
%DRVCWRITEFILE Write TXT verbatim to PATH.
fid = fopen(path, 'w');
fprintf(fid, '%s', txt);
fclose(fid);
end

function testDrivenGuardsOfDeconvolutionAndFilters(testCase)
%TESTDRIVENGUARDSOFDECONVOLUTIONANDFILTERS drives the operator guards of
%   basinDeconvolve, tvANSFilter and vdkApply. basinDeconvolve gets a
%   hand-built full-layout operator (V = Ut = I) whose gain lam./(lam + s)
%   is NaN (lam = s = 0), zero (lam = 0, s = 1) or whose s is NaN.
%   tvANSFilter gets the 12-month random field of testTvANSBlocksUnavailableID
%   with a wrong-size X, band edges that stop below Lmax, an all-zero
%   external NoiseCov (the VCE divides by diag(N) = 0, so s is Inf), and
%   a diagonal NoiseCov that is zero on the degree-2 rows only (below the
%   VCE degree, so s stays finite; the singular block makes the
%   generalised eig return Inf eigenvalues - the failure buildNoiseCov's
%   PD-guard comment records from real MATLAB runs). vdkApply gets
%   N + alpha*M = -I.
B = [1; 1];
op = struct('tYears', 2005, 'V', eye(2), 'Ut', eye(2), 'lam', [1; 1], ...
    's', NaN, 'Xfres', zeros(2, 1), 'model', zeros(2, 1));
verifyError(testCase, @() shLowLevel.basinDeconvolve(B, op), ...
    'shLowLevel:basinDeconvolve:nonFiniteOperator');
op.lam = [0; 0]; op.s = 0;                       % g = 0/0: A is NaN
verifyError(testCase, @() shLowLevel.basinDeconvolve(B, op), ...
    'shLowLevel:basinDeconvolve:nonFiniteA');
op.s = 1;                                        % g = 0: A = 0, finite
verifyError(testCase, @() shLowLevel.basinDeconvolve(B, op), ...
    'shLowLevel:basinDeconvolve:zeroA');

rng(31);
idx = shLowLevel.shIndex(4);
X = randn(idx.P, 12); t = 2002 + (0:11)'/12;
verifyError(testCase, @() shLowLevel.tvANSFilter(X(:, 1:11), t, idx), ...
    'shLowLevel:tvANSFilter:badSize');
verifyError(testCase, @() shLowLevel.tvANSFilter(X, t, idx, VCEBands = [0 2]), ...
    'shLowLevel:tvANSFilter:badBands');       % last edge 2 does not exceed Lmax 4
verifyError(testCase, @() shLowLevel.tvANSFilter(X, t, idx, Blocks = 'off', ...
    NoiseCov = zeros(idx.P)), 'shLowLevel:tvANSFilter:nonFiniteVCE');
Nsing = diag(double(idx.n >= 3));               % degree-2 rows carry no noise
verifyError(testCase, @() shLowLevel.tvANSFilter(X, t, idx, Blocks = 'on', ...
    NoiseCov = Nsing), 'shLowLevel:tvANSFilter:nonFiniteEig');

verifyError(testCase, @() shLowLevel.vdkApply(ones(2, 1), -2 * eye(2), ...
    [2; 3], [1; 1]), 'shLowLevel:vdkApply:notSPD');   % N + M = -I
end

function testDrivenGuardsOfCovarianceBuilders(testCase)
%TESTDRIVENGUARDSOFCOVARIANCEBUILDERS drives the guards of buildCondFun,
%   buildNoiseCov, buildSignalCov, evalMask and shEvalGFCT. buildCondFun's
%   zeroKernel is reached with R = 0 (kernelFactors refuses 1 + kn = 0
%   before it, so a zero radius is the input that makes the EWH kernel
%   vanish); buildNoiseCov gets constant residuals; buildSignalCov a block
%   N with the inhomogeneous mode; evalMask a text region; shEvalGFCT a
%   model with a term type it does not know, which it skips with a warning.
idx = shLowLevel.shIndex(4);
verifyError(testCase, @() shLowLevel.buildCondFun(idx, kn = zeros(5, 1), R = 0), ...
    'shLowLevel:buildCondFun:zeroKernel');
verifyError(testCase, @() shLowLevel.buildNoiseCov(zeros(idx.P, 3), idx), ...
    'shLowLevel:buildNoiseCov:allZeroVariance');
verifyError(testCase, @() shLowLevel.buildSignalCov(ones(idx.P, 3), ...
    struct('layout', 'blocks'), idx, Mode = 'inhomogeneous'), ...
    'shLowLevel:buildSignalCov:blocksIsotropicOnly');
verifyError(testCase, @() shLowLevel.evalMask(idx, "Elbe"), ...
    'shLowLevel:evalMask:badRegion');
vt = struct('type', 'xyz', 'n', 2, 'm', 0, 'C', 1, 'S', 0, ...
    't0', 2000, 't1', Inf, 'period', NaN);
model = struct('C', zeros(3), 'S', zeros(3), 'variableTerms', vt);
verifyWarning(testCase, @() shLowLevel.shEvalGFCT(model, 2010), ...
    'shLowLevel:shEvalGFCT:unknownType');
end

function testDrivenGuardsOfKalmanLane(testCase)
%TESTDRIVENGUARDSOFKALMANLANE drives the guards of estimateVAR,
%   kalmanFilter, rtsSmoother and neqCombine. estimateVAR fits a scalar
%   AR(1) to [1 1 1 1 0.5], whose lag-1 autocovariance 0.875 exceeds the
%   variance 0.85 (Phi = 1.03), and finishes after its warning.
%   kalmanFilter gets an epoch with both a solution and a NEQ, and one of
%   each with the wrong size. rtsSmoother gets a "matfile" filter whose
%   file does not exist. neqCombine gets one contribution with more
%   parameters than observations (redundancy 1 - 2 < 0), an all-zero
%   normal matrix (its inverse is Inf, the redundancy NaN, which the
%   red <= 0 test lets through and the invariant catches), and two
%   disagreeing contributions with MaxIter = 1.
X = [1 1 1 1 0.5];
verifyWarning(testCase, @() shLowLevel.estimateVAR(X), ...
    'shLowLevel:estimateVAR:unstable');

model = struct('Phi', {{0.5 * eye(2)}}, 'Q', eye(2), 'Sigma0', eye(2), ...
    'order', 1, 'P', 2);
both = struct('l', [1; 2], 'R', eye(2), 'N', eye(2), 'b', [1; 2]);
verifyError(testCase, @() shLowLevel.kalmanFilter(model, both), ...
    'shLowLevel:kalmanFilter:ambiguousObs');
verifyError(testCase, @() shLowLevel.kalmanFilter(model, ...
    struct('l', [1; 2; 3], 'R', eye(2))), 'shLowLevel:kalmanFilter:sizeMismatch');
verifyError(testCase, @() shLowLevel.kalmanFilter(model, ...
    struct('N', eye(3), 'b', [1; 2; 3])), 'shLowLevel:kalmanFilter:sizeMismatch');

filt = struct('storeCov', "matfile", 'covFile', string(tempname) + ".mat");
verifyError(testCase, @() shLowLevel.rtsSmoother(filt), ...
    'shLowLevel:rtsSmoother:covFileMissing');

verifyError(testCase, @() shLowLevel.neqCombine(struct('N', eye(2), ...
    'b', [1; 1], 'ltpl', 1, 'nobs', 1)), 'shLowLevel:neqCombine:nonpositiveRedundancy');
ws = warning('off', 'MATLAB:singularMatrix');
cl = onCleanup(@() warning(ws)); %#ok<NASGU>
verifyError(testCase, @() shLowLevel.neqCombine(struct('N', zeros(2), ...
    'b', [0; 0], 'ltpl', 1, 'nobs', 10)), 'shLowLevel:neqCombine:redundancyInvariant');
two = [struct('N', 1, 'b', 1, 'ltpl', 10, 'nobs', 5), ...
       struct('N', 1, 'b', 2, 'ltpl', 50, 'nobs', 5)];
verifyWarning(testCase, @() shLowLevel.neqCombine(two, MaxIter = 1), ...
    'shLowLevel:neqCombine:noConvergence');   % s2 moves from 1 to 2.06 / 10.3
end

function testNeqAddCoefficientsRefusesBadInput(testCase)
%TESTNEQADDCOEFFICIENTSREFUSESBADINPUT WP9 9f: each guard of
%   shLowLevel.neqAddCoefficients, driven with an input that passes the
%   guards before it - a normal equation that is not one or does not
%   match the index, observations without a field, of unequal length, or
%   naming no coefficient (an S at order 0), a non-positive or NaN sigma,
%   a degree above Lmax or of 0, and an extension that leaves a degree-1
%   coefficient unobserved.
idx = shLowLevel.shIndex(3);
P = idx.P;
neq = struct('N', eye(P), 'b', zeros(P, 1));
ok = struct('n', 2, 'm', 0, 'cs', 0, 'value', 1e-9, 'sigma', 1e-11);
f = @(q, o) shLowLevel.neqAddCoefficients(q, idx, o);
verifyError(testCase, @() f(struct('A', 1), ok), ...
    'shLowLevel:neqAddCoefficients:badNeq');
verifyError(testCase, @() f(struct('N', eye(P - 1), 'b', zeros(P - 1, 1)), ok), ...
    'shLowLevel:neqAddCoefficients:badNeq');
verifyError(testCase, @() f(neq, rmfield(ok, 'sigma')), ...
    'shLowLevel:neqAddCoefficients:badObs');
bad = ok; bad.m = [0; 0];
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:badObs');
bad = ok; bad.cs = 1;                               % S at order 0
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:badObs');
bad = ok; bad.sigma = 0;
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:badSigma');
bad = ok; bad.sigma = NaN;
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:badSigma');
bad = ok; bad.n = 4;                                % above Lmax 3
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:outOfRange');
bad = ok; bad.n = 0;
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:outOfRange');
bad = struct('n', [1; 1], 'm', [0; 1], 'cs', [0; 0], ...
    'value', [1e-10; 1e-10], 'sigma', [1e-11; 1e-11]);   % S11 missing
verifyError(testCase, @() f(neq, bad), 'shLowLevel:neqAddCoefficients:unobserved');
end

function testDrivenGuardsOfWritersAndPlots(testCase)
%TESTDRIVENGUARDSOFWRITERSANDPLOTS DRIVEN: the input guards of writeGFC,
%   writeFrames, plotCovariance, plotSHCoeffTriangle and plotSHSpectrum,
%   each reached with an input that passes every earlier check and fails
%   only the named one. The plots draw into an invisible figure's axes
%   (passed as Ax, so no gca opens a visible window); nothing is written
%   anywhere but a fresh temp folder, and every guard sits before fopen
%   or VideoWriter, so no file is created.
fig = figure('Visible', 'off');
figCl = onCleanup(@() close(fig)); %#ok<NASGU>
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>

% writeGFC: S one degree smaller than C (the square/size assert)
verifyError(testCase, @() shLowLevel.writeGFC(fullfile(d, 'a.gfc'), ...
    zeros(3), zeros(2), 3.986004415e14, 6378136.3), ...
    'shLowLevel:writeGFC:badInput');
% writeGFC: a folder that does not exist, so fopen returns -1
verifyError(testCase, @() shLowLevel.writeGFC( ...
    fullfile(d, 'noSuchFolder', 'a.gfc'), zeros(3), zeros(3), ...
    3.986004415e14, 6378136.3), 'shLowLevel:writeGFC:cannotOpen');

% writeFrames: H x W x 3 x 0 passes the size assert (ndims 4), T = 0
verifyError(testCase, @() shLowLevel.writeFrames( ...
    uint8(zeros(4, 4, 3, 0)), fullfile(d, 'a.avi')), ...
    'shLowLevel:writeFrames:noFrames');

% plotCovariance: M one row and column larger than idx.P
idx = shLowLevel.shIndex(4);
verifyError(testCase, @() shLowLevel.plotCovariance(eye(idx.P + 1), idx, ...
    Ax = axes('Parent', fig)), 'shLowLevel:plotCovariance:badSize');

% plotSHCoeffTriangle: RefC (difference mode) without RefS
C = tril(ones(5)); S = tril(ones(5), -1);
verifyError(testCase, @() shLowLevel.plotSHCoeffTriangle(C, S, ...
    'RefC', 0 * C, 'Ax', axes('Parent', fig)), ...
    'shLowLevel:plotSHCoeffTriangle:needRefS');

% plotSHSpectrum: a degree-domain spectrum without degAmplitude, the
% field the default Quantity "amplitude" reads
verifyError(testCase, @() shLowLevel.plotSHSpectrum( ...
    struct('degree', 0:5), 'Ax', axes('Parent', fig)), ...
    'shLowLevel:plotSHSpectrum:missingField');
end

function testDrivenGuardsOfClassMethodsE(testCase)
%TESTDRIVENGUARDSOFCLASSMETHODSE DRIVEN: addDegree1's two guards after
%   the epoch check, toGrid's empty-series assert, and mean's sparse-window
%   warning. addDegree1 gets a finite epoch so noEpoch stays silent; the
%   empty series is a logical select that keeps nothing (the constructor
%   refuses zero epochs itself); the window of mean holds 12 monthly
%   epochs in a 6-year Range, coverage 12*(1/12)/6 = 0.17 < 0.5, with
%   12 >= the 6 parameters "model" needs, so the call finishes.
tn = struct('epochs', 2008.29, 'C10', 1e-10, 'C11', 2e-10, 'S11', 3e-10, ...
    'sigmaC10', 1e-12, 'sigmaC11', 1e-12, 'sigmaS11', 1e-12);
% nmax 0: a 1 x 1 model cannot hold degree 1
g0 = shCoefficients(0, 0, Epoch = 2008.29);
verifyError(testCase, @() g0.addDegree1(tn), ...
    'shCoefficients:addDegree1:badIndex');
% 2010.0 is 1.71 yr from the only record, over the 0.05 yr Tolerance
g3 = shCoefficients(zeros(3), zeros(3), Epoch = 2010.0);
verifyError(testCase, @() g3.addDegree1(tn), ...
    'shCoefficients:addDegree1:epochNotInTable');

t = 2004 + ((0:11)' + 0.5) / 12;
ts = shSeries(ones(3, 3, 12), Ss = zeros(3, 3, 12), Epochs = t);
ts0 = ts.select(false(1, ts.nEpochs));
verifyEqual(testCase, ts0.nEpochs, 0);
verifyError(testCase, @() ts0.toGrid(-60:60:60, 0:90:270), ...
    'shSeries:toGrid:empty');

verifyWarning(testCase, @() ts.mean(Range = [2004 2010], ...
    Estimator = "model"), 'shSeries:mean:sparseWindow');
end

% ------------------------------------------- downloadData (v9.1.0)

function testDownloadDataGuards(testCase)
%TESTDOWNLOADDATAGUARDS v9.1.0: every refusal of shLowLevel.downloadData
%   that an offline input reaches, each before any request leaves the
%   machine except the last: a TN fetch from 127.0.0.1:1, which refuses at
%   once (about 3 s per attempt on Windows, A36), so the transport gives
%   up after MaxTries = 1 and the failure names httpFailed. The behaviour
%   on mirrors is in testRobustness/testDownload*. Every call names an
%   existing pool (v13.0.0: without DataPool or Dest the call refuses
%   with noDataPool first, testDownloadDataNeedsADataPool).
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d)); %#ok<NASGU>
empt = fullfile(d, 'empty'); mkdir(empt);
% the products without a catalogue
for p = ["tn", "ddk", "gax", "gravis", "loveNumbers", "mascon"]
    verifyError(testCase, @() shLowLevel.downloadData(p, List = true, DataPool = d), ...
        'shLowLevel:downloadData:listNotOffered');
end
% nothing downloaded lands in the toolbox
root = fileparts(which('setup_shAnalysis'));
verifyError(testCase, @() shLowLevel.downloadData("tn", ...
    Dest = string(fullfile(root, 'data', 'TN')), Quiet = true), ...
    'shLowLevel:downloadData:destInToolbox');
verifyFalse(testCase, isfolder(fullfile(root, 'data', 'TN')));
% ITSG: the selection and its checks, before any listing
verifyError(testCase, @() shLowLevel.downloadData("itsg", Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:noSelection');
verifyError(testCase, @() shLowLevel.downloadData("itsg", ["", ""], Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:noSelection');
verifyError(testCase, @() shLowLevel.downloadData("itsg", "2010-4", Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:badMonth');
verifyError(testCase, @() shLowLevel.downloadData("itsg", 1990, Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:badMonth');
verifyError(testCase, @() shLowLevel.downloadData("itsg", "2010-04", Nmax = 40, ...
    Quiet = true, DataPool = d), 'shLowLevel:downloadData:badNmax');
verifyError(testCase, @() shLowLevel.downloadData("itsg", "2010-04", Daily = true, ...
    Nmax = 96, Quiet = true, DataPool = d), 'shLowLevel:downloadData:badNmax');
verifyError(testCase, @() shLowLevel.downloadData("itsg", "all", Daily = true, ...
    BaseURL = string(empt), Quiet = true, DataPool = d), 'shLowLevel:downloadData:allDaily');
verifyError(testCase, @() shLowLevel.downloadData("itsg", "all", ...
    Release = "ITSG-Grace2018", BaseURL = string(empt), ...
    Dest = string(fullfile(d, 'itsg')), Quiet = true), ...
    'shLowLevel:downloadData:emptyFolder');
verifyError(testCase, @() shLowLevel.downloadData("itsg", List = true, ...
    BaseURL = string(empt), DataPool = d), 'shLowLevel:downloadData:noITSGRelease');
% ICGEM: selection, resolution against a catalogue, the catalogue pages
verifyError(testCase, @() shLowLevel.downloadData("icgem", Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:noSelection');
T = table((1:3)', ["01_A"; "01_B"; "01_C"], ["TC"; "TC"; "TD"], ...
    ["Series A"; "Series B"; "Other"], ...
    ["01_A/TC/Series A"; "01_B/TC/Series B"; "01_C/TD/Other"], ...
    ["u1"; "u2"; "u3"], ["z1"; "z2"; "z3"], 'VariableNames', ...
    {'idx', 'group', 'center', 'series', 'path', 'url', 'zip'});
verifyError(testCase, @() shLowLevel.downloadData("icgem", "no_such_series", ...
    Catalogue = T, Quiet = true, DataPool = d), 'shLowLevel:downloadData:notFound');
verifyError(testCase, @() shLowLevel.downloadData("icgem", ["no_a", "no_b"], ...
    Catalogue = T, Quiet = true, DataPool = d), 'shLowLevel:downloadData:notFound');
verifyError(testCase, @() shLowLevel.downloadData("icgem", "Series", ...
    Catalogue = T, Quiet = true, DataPool = d), 'shLowLevel:downloadData:ambiguous');
verifyError(testCase, @() shLowLevel.downloadData("icgem", 7, ...
    Catalogue = T, Quiet = true, DataPool = d), 'shLowLevel:downloadData:badIdx');
verifyError(testCase, @() shLowLevel.downloadData("icgem", ...
    table("m", 'VariableNames', {'name'}), Dest = string(d), Quiet = true), ...
    'shLowLevel:downloadData:badRow');
pg = fullfile(d, 'page.html');
fid = fopen(pg, 'w'); fprintf(fid, '<html><body>nothing here</body></html>\n'); fclose(fid);
verifyError(testCase, @() shLowLevel.downloadData("icgem", List = true, ...
    BaseURL = string(pg), DataPool = d), 'shLowLevel:downloadData:parseFailed');
verifyError(testCase, @() shLowLevel.downloadData("icgem", "01_A/TC/Series A", ...
    List = true, BaseURL = string(pg), DataPool = d), 'shLowLevel:downloadData:noSeriesFiles');
% a catalogue page read from a file: the series and their archive links
fid = fopen(pg, 'w');
fprintf(fid, ['<a href="/sp/01_GRACE/CSR/CSR%%20Release%%2006">x</a>\n' ...
    '<a href="/sp/02_COST-G_/COST-G_RL02">y</a>\n']);
fclose(fid);
Tc = shLowLevel.downloadData("icgem", List = true, BaseURL = string(pg), DataPool = d);
verifyEqual(testCase, Tc.center, ["CSR"; "COST-G"]);
verifyEqual(testCase, Tc.zip(2), "https://icgem.gfz.de/getseries/02_COST-G_/COST-G_RL02");
% GAX: an unknown product, before any listing
verifyError(testCase, @() shLowLevel.downloadData("gax", "GAX", ...
    Dest = string(d), Quiet = true), 'shLowLevel:downloadData:badProduct');
% GravIS, Love numbers and "all" (v9.2.0): each refusal before any listing
verifyError(testCase, @() shLowLevel.downloadData("gravis", ["aux", "grid"], ...
    Dest = string(d), Quiet = true), 'shLowLevel:downloadData:badGravISItem');
verifyError(testCase, @() shLowLevel.downloadData("loveNumbers", ...
    "loadLoveNumbers_PREM.txt", Dest = string(d), Quiet = true), ...
    'shLowLevel:downloadData:unknownLoveFile');
verifyError(testCase, @() shLowLevel.downloadData("mascon", ...
    "../CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc", ...
    Dest = string(d), Quiet = true), 'shLowLevel:downloadData:badMasconName');
verifyError(testCase, @() shLowLevel.downloadData("mascon", "mascons.zip", ...
    Dest = string(d), Quiet = true), 'shLowLevel:downloadData:badMasconName');
verifyError(testCase, @() shLowLevel.downloadData("all", ["tn", "jpl"], ...
    Quiet = true, DataPool = d), 'shLowLevel:downloadData:badAllProduct');
verifyError(testCase, @() shLowLevel.downloadData("all", Dest = string(d), ...
    Quiet = true), 'shLowLevel:downloadData:allOption');
verifyError(testCase, @() shLowLevel.downloadData("all", Release = "RL06.3", ...
    Quiet = true, DataPool = d), 'shLowLevel:downloadData:allOption');
verifyError(testCase, @() shLowLevel.downloadData("all", List = true, DataPool = d), ...
    'shLowLevel:downloadData:allOption');
verifyError(testCase, @() shLowLevel.downloadData("all", ...
    BaseURL = "https://example.org/mirror", Quiet = true, DataPool = d), ...
    'shLowLevel:downloadData:allOption');
% DDK: a PRESENT file whose refresh does not parse stays as it was
mir = fullfile(d, 'mirror'); mkdir(mir);
nm = shLowLevel.ddkNames();
fid = fopen(fullfile(mir, char(nm(3))), 'w'); fprintf(fid, 'not a filter\n'); fclose(fid);
dd = fullfile(d, 'DDK'); mkdir(dd);
fid = fopen(fullfile(dd, char(nm(3))), 'w'); fprintf(fid, 'placeholder\n'); fclose(fid);
verifyWarning(testCase, @() shLowLevel.downloadData("ddk", 3, Dest = string(dd), ...
    BaseURL = string(mir), Update = true, Quiet = true), ...
    'shLowLevel:downloadData:updateFailed');
verifyEqual(testCase, fileread(fullfile(dd, char(nm(3)))), sprintf('placeholder\n'));
% the transport gives up: refused at once, one attempt
[f, iTN] = shLowLevel.downloadData("tn", "CSR", TN14 = false, ...
    Dest = string(fullfile(d, 'TN')), BaseURL = "https://127.0.0.1:1", ...
    Timeout = 2, MaxTries = 1, Quiet = true);
verifyEmpty(testCase, f);
verifyNumElements(testCase, iTN.failed, 1);
verifyTrue(testCase, contains(iTN.failed, "shLowLevel:downloadData:httpFailed") ...
    && contains(iTN.failed, "after 1 attempts"), iTN.failed);
verifyError(testCase, @() shLowLevel.downloadData("tn", MaxTries = 0, DataPool = d), ...
    'shLowLevel:options:badRange');
end

% ------------------------------------------- the excerpt record (8.0.0)
% tests/data/SOURCES.json records every excerpt committed in
% tests/data/excerpts (shxTestDataDir): its source, licence, cut, the
% original's SHA-256 and its own, cut by tests/data/make_excerpts.m. The
% four tests below hold it to the folder and to the code in both
% directions, reading the names from the suites rather than restating
% them here, and hold the folder to the plan's limits (D4: 5 MB in all,
% 1 MB per file).

function testFixtureListIsWellFormed(testCase)
%TESTFIXTURELISTISWELLFORMED The record's contract: schema 2, the folder
%   tests/data/excerpts, and per file a bare unique name, its source,
%   licence and cut as text, two SHA-256 digests (64 lower-case hex) and
%   its size. A file copied whole has the original's digest.
S = fixtureList(testCase);
verifyEqual(testCase, S.schema, 2, 'SOURCES.json: schema');
verifyEqual(testCase, string(S.folder), "tests/data/excerpts");
F = S.files;
assertNotEmpty(testCase, F, 'SOURCES.json lists no excerpt');
textFields = ["file" "source" "licence" "cut" "originalSha256" "sha256"];
for k = 1:numel(F)
    absent = setdiff([textFields "bytes"], string(fieldnames(F(k))'));
    verifyEmpty(testCase, absent, sprintf('file %d lacks: %s', k, ...
        strjoin(absent, ', ')));
    if ~isempty(absent), continue; end
    for fld = textFields
        verifyTrue(testCase, ischar(F(k).(fld)) && ~isempty(F(k).(fld)), ...
            sprintf('file %d: %s must be non-empty text', k, fld));
    end
    for fld = ["originalSha256" "sha256"]
        verifyTrue(testCase, ~isempty(regexp(F(k).(fld), '^[0-9a-f]{64}$', ...
            'once')), sprintf('%s: %s is not a SHA-256', F(k).file, fld));
    end
    verifyFalse(testCase, contains(F(k).file, ["/" "\"]), ...
        sprintf('%s: a file must be a bare name', F(k).file));
    if F(k).cut == "whole file"
        verifyEqual(testCase, F(k).sha256, F(k).originalSha256, F(k).file);
    end
end
names = string({F.file});
verifyEqual(testCase, numel(unique(names)), numel(names), ...
    'SOURCES.json: a file name appears twice');
end

function testFixtureListCoversEveryFixtureTheSuitesOpen(testCase)
%TESTFIXTURELISTCOVERSEVERYFIXTURETHESUITESOPEN Every literal name a
%   suite joins to the fixture folder - fullfile(shxTestDataDir(), ...),
%   fullfile(<x>.TestData.dataDir, ...), or a variable assigned from
%   either in the same function - is listed. One name is opened on
%   purpose without existing, and is the exact set below:
%     nope.shm  testCorrectness asserts readSHM's refusal of a missing
%               file in the fixture folder.
opened = fixtureNamesOpened(testCase);
% an extraction that finds nothing is a broken instrument
assertNotEmpty(testCase, opened, 'no fixture name found in tests/*.m');
missingByDesign = "nope.shm";
verifyEqual(testCase, setdiff(opened, fixtureListFiles(testCase)), ...
    missingByDesign, 'fixture names the suites open that SOURCES.json lacks');
end

function testEveryListedFixtureIsNamedOrCarried(testCase)
%TESTEVERYLISTEDFIXTUREISNAMEDORCARRIED The converse: a listed excerpt is
%   named by the repository's code - a suite, or a tool under tools/
%   (gravis_gis_basins.geojson is read by tools/audit/audit_gravis.m).
%   Since v8.0.0 the excerpts are committed, so there is no fixture set
%   that could carry an unnamed one: a file nothing reads is dead weight
%   in the 5 MB.
listed = fixtureListFiles(testCase);
code = suiteCode(testCase) + newline + toolCode(testCase);
named = arrayfun(@(f) contains(code, f), listed);
verifyEmpty(testCase, listed(~named), ...
    'listed in SOURCES.json, named by no suite or tool');
end

function testFixtureFolderHoldsEveryListedFile(testCase)
%TESTFIXTUREFOLDERHOLDSEVERYLISTEDFILE What the record promises is what
%   the folder holds, byte for byte: each listed excerpt with its size and
%   SHA-256, and nothing else but README.md. The folder keeps to the plan's
%   limits (D4): 5 MB in all, 1 MB per file. A CRLF checkout would change
%   the digests; .gitattributes marks the folder -text for that reason.
d = shxTestDataDir();
assertTrue(testCase, isfolder(d), "no excerpt folder: " + d);
S = fixtureList(testCase);
F = S.files;
for k = 1:numel(F)
    f = fullfile(d, F(k).file);
    verifyTrue(testCase, isfile(f), "missing excerpt: " + F(k).file);
    if ~isfile(f), continue; end
    info = dir(f);
    verifyEqual(testCase, info.bytes, F(k).bytes, F(k).file);
    verifyLessThanOrEqual(testCase, info.bytes, 1e6, ...
        F(k).file + ": more than 1 MB (D4)");
    verifyEqual(testCase, sha256OfFile(f), string(F(k).sha256), F(k).file);
end
L = dir(d); L = L(~[L.isdir]);
verifyEqual(testCase, sort(string({L.name})), ...
    sort([fixtureListFiles(testCase), "README.md"]), ...
    'the excerpt folder holds exactly the recorded files and README.md');
verifyLessThanOrEqual(testCase, sum([L.bytes]), 5e6, ...
    'the excerpts exceed 5 MB (D4)');
end

% ---- WP17 (numerics review 9.3.1) ----
function testMcPropagateSeedRestoresTheCallersRng(testCase)
%TESTMCPROPAGATESEEDRESTORESTHECALLERSRNG L-009, numerics review 9.3.1:
%   Seed= makes the draws reproducible, but must not leave the global
%   generator reseeded behind the caller's back. Oracle: the next draw
%   after the call equals the next draw without it, on the normal path
%   and when FUN throws mid-loop.
g = shCoefficients(zeros(4), zeros(4), SigmaC = 1e-10 * tril(ones(4)), ...
    SigmaS = 1e-10 * tril(ones(4), -1));
sCaller = rng;
cleanup = onCleanup(@() rng(sCaller));
rng(42, 'twister'); s0 = rng; x0 = rand;
rng(s0);
shLowLevel.mcPropagate(@(gs) gs.C(3, 1), g, N = 5, Seed = 1);
verifyEqual(testCase, rand, x0, 'the caller''s rng state was not restored');
rng(s0);
verifyError(testCase, @() shLowLevel.mcPropagate(@mcPropagateThrows, ...
    g, N = 5, Seed = 1), 'test:mcPropagate:boom');
verifyEqual(testCase, rand, x0, 'not restored after FUN threw');
o1 = shLowLevel.mcPropagate(@(gs) gs.C(3, 1), g, N = 5, Seed = 1);
o2 = shLowLevel.mcPropagate(@(gs) gs.C(3, 1), g, N = 5, Seed = 1);
verifyTrue(testCase, isequal(o1, o2), 'the same Seed must give the same draws');
clear cleanup
end

function testOperandsRefuseATideMismatch(testCase)
%TESTOPERANDSREFUSEATIDEMISMATCH N-003, numerics review 9.3.1: plus and
%   minus refuse two STATED tide systems that differ, because their C20
%   differ by the permanent tide. The offset is IERS 2010 eq. 6.13/6.14:
%   dC20perm = A0 H0 k20 = 4.4228e-8 * (-0.31460) * 0.30190 = -4.2e-9, the
%   zero-tide minus the tide-free C20 - 0.79 m EWH at nmax 60, against a
%   monthly C20 signal of about 1e-10. Oracle: that offset, which the
%   unlabelled difference returns exactly; the identifier; no tolerance.
%   An operand stating none ("unknown" or "") passes, and the result keeps
%   the left operand's label. (Replaces probes_g6/minusRefusesTideSystemMismatch.)
dPerm = 4.4228e-8 * (-0.31460) * 0.30190;           % IERS 2010 eq. 6.14
s0 = rng; rng(17, 'twister');
C = tril(randn(5)) * 1e-10; S = tril(randn(5), -1) * 1e-10;
rng(s0);
C(3, 1) = -4.84165e-4;
Cz = C; Cz(3, 1) = C(3, 1) + dPerm;                 % eq. 6.13: the same field
tf = shCoefficients(C, S, TideSystem = "tide_free");
zt = shCoefficients(Cz, S, TideSystem = "zero_tide");
% what the refusal protects: unlabelled, the difference IS the offset
d = shCoefficients(Cz, S) - shCoefficients(C, S);
verifyEqual(testCase, d.C(3, 1), Cz(3, 1) - C(3, 1));
verifyLessThan(testCase, abs(d.C(3, 1) - dPerm), 1e-15);
verifyError(testCase, @() zt - tf, 'shCoefficients:operands:tideMismatch');
verifyError(testCase, @() zt + tf, 'shCoefficients:operands:tideMismatch');
verifyError(testCase, @() tf - shCoefficients(C, S, TideSystem = "mean_tide"), ...
    'shCoefficients:operands:tideMismatch');
% the same system passes, in any letter case
z2 = shCoefficients(Cz, S, TideSystem = "Zero_Tide");
dz = zt - z2;
verifyEqual(testCase, dz.C, zeros(5));
% unknown or empty on either side passes; the left label is kept
u = shCoefficients(C, S);
e = shCoefficients(C, S, TideSystem = "");
r1 = zt - u; r2 = u - zt; r3 = tf + e; r4 = e - zt;
verifyEqual(testCase, r1.tideSystem, "zero_tide");
verifyEqual(testCase, r2.tideSystem, "unknown");
verifyEqual(testCase, r3.tideSystem, "tide_free");
verifyEqual(testCase, r4.C(3, 1), C(3, 1) - Cz(3, 1));
end

function testSeriesCarriesAndChecksTheTideSystem(testCase)
%TESTSERIESCARRIESANDCHECKSTHETIDESYSTEM N-003, numerics review 9.3.1:
%   shSeries carries the tide system of its elements, refuses an array
%   whose elements state different ones, takes it as TideSystem= in the
%   raw-stack form (default "unknown"), hands it to at() and mean(), and
%   minus, restore and combineCenters refuse a different stated system on
%   the other side. bridgeGaps keeps REF's: its offset calibration takes
%   up the permanent tide. Oracle: the labels and identifiers; no
%   tolerance.
dPerm = 4.4228e-8 * (-0.31460) * 0.30190;           % IERS 2010 eq. 6.14
C = zeros(4); S = zeros(4); C(3, 1) = -4.84165e-4;
Cz = C; Cz(3, 1) = C(3, 1) + dPerm;
zt = @(t) shCoefficients(Cz, S, Epoch = t, TideSystem = "zero_tide");
tf = @(t) shCoefficients(C, S, Epoch = t, TideSystem = "tide_free");
un = @(t) shCoefficients(Cz, S, Epoch = t);             % zero-tide values, no label
tsZ = shSeries([zt(2010.04); zt(2010.12); un(2010.21)]);
verifyEqual(testCase, tsZ.tideSystem, "zero_tide", 'from the elements');
g3 = tsZ.at(3); gm = tsZ.mean(); tsU = shSeries([un(2010.04); un(2010.12)]);
verifyEqual(testCase, g3.tideSystem, "zero_tide", 'at() drops it');
verifyEqual(testCase, gm.tideSystem, "zero_tide", 'mean() drops it');
verifyEqual(testCase, tsU.tideSystem, "unknown");
verifyError(testCase, @() shSeries([zt(2010.04); tf(2010.12)]), ...
    'shSeries:shSeries:tideMismatch');
% raw-stack form: an option, "unknown" by default
raw = shSeries(cat(3, C, C, C), Ss = cat(3, S, S, S), ...
    Epochs = [2010.04; 2010.12; 2010.21]);
verifyEqual(testCase, raw.tideSystem, "unknown");
tsF = shSeries(cat(3, C, C, C), Ss = cat(3, S, S, S), ...
    Epochs = [2010.04; 2010.12; 2010.21], TideSystem = "tide_free");
verifyEqual(testCase, tsF.tideSystem, "tide_free");
% minus against a field and against a series
verifyError(testCase, @() tsZ - tf(NaN), 'shSeries:minus:tideMismatch');
verifyError(testCase, @() tsZ - tsF, 'shSeries:minus:tideMismatch');
dz = tsZ - zt(NaN);
verifyEqual(testCase, dz.tideSystem, "zero_tide");
verifyEqual(testCase, squeeze(dz.Cs(3, 1, :)), zeros(3, 1));
r1 = tsZ - raw; r2 = raw - tf(NaN);
verifyEqual(testCase, r1.tideSystem, "zero_tide", 'unknown passes');
verifyEqual(testCase, r2.tideSystem, "unknown", 'unknown passes');
% restore and combineCenters
verifyError(testCase, @() tsZ.restore(tsF), 'shSeries:restore:tideMismatch');
r3 = tsZ.restore(raw);
verifyEqual(testCase, r3.tideSystem, "zero_tide");
verifyError(testCase, @() shLowLevel.combineCenters({tsZ, raw, tsF}), ...
    'shLowLevel:combineCenters:tideMismatch');
verifyError(testCase, @() tsZ.combineCenters({tsF}), ...
    'shLowLevel:combineCenters:tideMismatch');
end

function y = mcPropagateThrows(~)
% a functional that fails, for testMcPropagateSeedRestoresTheCallersRng
y = [];
error('test:mcPropagate:boom', 'the functional failed');
end

% ---- WP19 (numerics review 9.3.1) ----
function testShReadGFCLayoutAndNormIDs(testCase)
%TESTSHREADGFCLAYOUTANDNORMIDS R-007 / N-007, numerics review 9.3.1:
%   a header norm other than fully_normalized is refused, not read as
%   fully normalised (the probe's C20 came back sqrt(5) too large), and
%   a time-variable record shorter than the header's errors layout is
%   refused - on the line parser and on the bulk path.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d));
hdr = 'product_type gravity_field\nmax_degree 2\n';
f = fullfile(d, 'unn.gfc');
drvAWriteText(f, sprintf([hdr 'norm unnormalized\nerrors no\nend_of_head ===\n' ...
    'gfc 0 0 1.0 0.0\ngfc 2 0 -1.0826e-03 0.0\n']));
verifyError(testCase, @() shLowLevel.shReadGFC(f), ...
    'shLowLevel:shReadGFC:notFullyNormalized');
% icgem2.0 gfct without t1 (2-sigma layout: 8 parameters needed)
f = fullfile(d, 'v2short.gfc');
drvAWriteText(f, sprintf([hdr 'format icgem2.0\nerrors formal\nend_of_head ===\n' ...
    'gfct 2 0 -4.0e-04 0.0 1e-12 0.0 20050101.0000\n']));
verifyError(testCase, @() shLowLevel.shReadGFC(f), 'shLowLevel:shReadGFC:badLayout');
% icgem1.0 "errors no" acos without its period
f = fullfile(d, 'v1short.gfc');
drvAWriteText(f, sprintf([hdr 'errors no\nend_of_head ===\n' ...
    'gfct 2 0 -4.0e-04 0.0 20050101\nacos 2 0 2.0e-11 0.0\n']));
verifyError(testCase, @() shLowLevel.shReadGFC(f), 'shLowLevel:shReadGFC:badLayout');
end

function testIcgemDate2YearBadDateID(testCase)
%TESTICGEMDATE2YEARBADDATEID N-020, numerics review 9.3.1: a date code
%   with a month, day, hour or minute out of range is refused instead of
%   being carried into the next day or month (day 32, minute 61 and
%   hour 24 read as later dates before).
for v = [20040230, 20050229, 20041301, 20040132, 20040101.2400, 20040101.0061]
    verifyError(testCase, @() shLowLevel.icgemDate2Year(v), ...
        'shLowLevel:icgemDate2Year:badDate', sprintf('%.4f', v));
end
end

function testHydroExtremeIndexNotMidMonthID(testCase)
%TESTHYDROEXTREMEINDEXNOTMIDMONTHID N-021, numerics review 9.3.1 (Q3:
%   mid-month epochs are required): a monthly series whose epochs are
%   month starts (1st, 00:00) is refused by DSI and WSDI; StorageDeficit,
%   which does not bin by month, takes it, and so does daily data under
%   Climatology = "monthly".
ep = zeros(120, 1);
for k = 1:120
    y = 2003 + floor((k - 1) / 12); mo = mod(k - 1, 12) + 1;
    ep(k) = y + days(datetime(y, mo, 1) - datetime(y, 1, 1)) / ...
        days(datetime(y + 1, 1, 1) - datetime(y, 1, 1));
end
x = sin(2 * pi * ep);
verifyError(testCase, @() shLowLevel.hydroExtremeIndex(x, ep), ...
    'shLowLevel:hydroExtremeIndex:notMidMonth');
verifyError(testCase, @() shLowLevel.hydroExtremeIndex(x, ep, Method = "WSDI"), ...
    'shLowLevel:hydroExtremeIndex:notMidMonth');
Sd = shLowLevel.hydroExtremeIndex(x, ep, Method = "StorageDeficit");
verifyNumElements(testCase, Sd, numel(x));
epd = 2015 + (0:3*365-1)' / 365;               % daily, 00:00
[~, info] = shLowLevel.hydroExtremeIndex(sin(2 * pi * epd), epd, ...
    Climatology = "monthly", Detrend = "none");
verifyEqual(testCase, sum(info.nPerMonth), numel(epd));
end

% ---- WP20 (numerics review 9.3.1) ----
function testSignalVarianceKaulaNotFiniteID(testCase)
%TESTSIGNALVARIANCEKAULANOTFINITEID R-003, numerics review 9.3.1: one
%   NaN epoch made its calendar month's [a, b] NaN and, through the
%   fallback median, every absent month's too; a NaN epoch was binned as
%   January. Both are refused (the probe's case: one gap month, May).
rng(13);
L = 30; T = 36;
Cs = zeros(L+1, L+1, T); Ss = Cs;
for l = 2:L
    sc = 2e-9 * l^-1.2 / sqrt(2*l + 1);
    Cs(l+1, 1:l+1, :) = sc * randn(1, l+1, T);
    Ss(l+1, 2:l+1, :) = sc * randn(1, l, T);
end
ep = 2003 + ((0:T-1)' + 0.5) / 12;
ab = shLowLevel.signalVarianceKaula(Cs, Ss, ep, LRange = [5 30]);
verifyTrue(testCase, all(isfinite(ab(:))));
CsN = Cs; CsN(:, :, 5) = NaN;
verifyError(testCase, @() shLowLevel.signalVarianceKaula(CsN, Ss, ep, ...
    LRange = [5 30]), 'shLowLevel:signalVarianceKaula:notFinite');
SsI = Ss; SsI(3, 2, 7) = Inf;
verifyError(testCase, @() shLowLevel.signalVarianceKaula(Cs, SsI, ep, ...
    LRange = [5 30]), 'shLowLevel:signalVarianceKaula:notFinite');
epN = ep; epN(4) = NaN;
verifyError(testCase, @() shLowLevel.signalVarianceKaula(Cs, Ss, epN, ...
    LRange = [5 30]), 'shLowLevel:signalVarianceKaula:notFinite');
end

function testVceRescaleNotFiniteID(testCase)
%TESTVCERESCALENOTFINITEID R-003, numerics review 9.3.1: a month with a
%   NaN residual in the noise band got s = eps (median NaN, floored),
%   i.e. near-infinite weight downstream. It is refused.
rng(21);
idx = shLowLevel.shIndex(10);
X = randn(idx.P, 3);
s = shLowLevel.vceRescale(eye(idx.P), X, idx);
verifyTrue(testCase, all(isfinite(s)));
X(end, 2) = NaN;                                  % a degree-10 row
verifyError(testCase, @() shLowLevel.vceRescale(eye(idx.P), X, idx), ...
    'shLowLevel:vceRescale:notFinite');
end

function testThreeCorneredHatNotFiniteID(testCase)
%TESTTHREECORNEREDHATNOTFINITEID R-003, numerics review 9.3.1: an
%   all-NaN series made every LS variance NaN, reported as sigma 0
%   (max(NaN, 0) = 0) with clipped = false. Non-finite input is refused.
rng(22);
verifyError(testCase, @() shLowLevel.threeCorneredHat([randn(20, 2), ...
    NaN(20, 1)]), 'shLowLevel:threeCorneredHat:notFinite');
X = randn(20, 3); X(4, 1) = Inf;
verifyError(testCase, @() shLowLevel.threeCorneredHat(X), ...
    'shLowLevel:threeCorneredHat:notFinite');
end

function testEstimateVARNotFiniteAndZeroVarianceIDs(testCase)
%TESTESTIMATEVARNOTFINITEANDZEROVARIANCEIDS R-011, numerics review
%   9.3.1: a NaN in X, or an all-zero state row, gave a NaN model with
%   only MATLAB's singular-matrix warning. Both are refused; Shrink > 0
%   regularises the zero row and the call then runs (finite model).
rng(23);
X = randn(4, 200);
Xn = X; Xn(2, 7) = NaN;
verifyError(testCase, @() shLowLevel.estimateVAR(Xn), ...
    'shLowLevel:estimateVAR:notFinite');
Xz = X; Xz(2, :) = 0;
for st = ["full", "diagonal"]
    verifyError(testCase, @() shLowLevel.estimateVAR(Xz, Structure = st), ...
        'shLowLevel:estimateVAR:zeroVariance', char(st));
end
m = shLowLevel.estimateVAR(Xz, Shrink = 0.1);
verifyTrue(testCase, all(isfinite(m.Phi{1}(:))) && all(isfinite(m.Q(:))));
end

function testBuildNoiseCovNotFiniteAndTooFewEpochsIDs(testCase)
%TESTBUILDNOISECOVNOTFINITEANDTOOFEWEPOCHSIDS R-003, numerics review
%   9.3.1: one NaN residual gave a NaN block silently, an all-NaN Xres
%   the misleading allZeroVariance ("exactly constant"), and T = 1 a
%   block filled with the variance across coefficients. All refused.
rng(24);
idx = shLowLevel.shIndex(6);
Xr = randn(idx.P, 20);
Xn = Xr; Xn(5, 3) = NaN;
verifyError(testCase, @() shLowLevel.buildNoiseCov(Xn, idx), ...
    'shLowLevel:buildNoiseCov:notFinite');
verifyError(testCase, @() shLowLevel.buildNoiseCov(NaN(idx.P, 20), idx), ...
    'shLowLevel:buildNoiseCov:notFinite');
verifyError(testCase, @() shLowLevel.buildNoiseCov(Xr(:, 1), idx), ...
    'shLowLevel:buildNoiseCov:tooFewEpochs');
N = shLowLevel.buildNoiseCov(Xr(:, 1:2), idx);   % two epochs suffice
verifyTrue(testCase, all(isfinite(N(:))));
end

function testEofSeparateNotFiniteID(testCase)
%TESTEOFSEPARATENOTFINITEID R-003, numerics review 9.3.1: a NaN in the
%   residual stack ran through, kept no mode and reported rmsNoise NaN
%   without an error. It is refused, as is a non-finite weight.
rng(25);
R = randn(50, 30);
Rn = R; Rn(3, 4) = NaN;
verifyError(testCase, @() shLowLevel.eofSeparate(Rn, ones(50, 1)), ...
    'shLowLevel:eofSeparate:notFinite');
w = ones(50, 1); w(2) = Inf;
verifyError(testCase, @() shLowLevel.eofSeparate(R, w), ...
    'MATLAB:validators:mustBeFinite');
end

function testTrendBreaksNonFiniteAndNoDofIDs(testCase)
%TESTTRENDBREAKSNONFINITEANDNODOFIDS N-017, numerics review 9.3.1: a NaN
%   coefficient gave F = 0, p = 1 ("no break"), and T equal to the
%   parameter count (d2 = 0) gave p = 0 ("break") everywhere. A NaN or
%   Inf stack, a NaN epoch and d2 < 1 are refused; d2 = 1 runs.
ts = randomSeries(2, 40);
Cs = ts.Cs; Cs(2, 1, 9) = NaN;
tN = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs, GM = ts.GM, R = ts.R);
verifyError(testCase, @() tN.trendBreaks(Breaks = 2021), ...
    'shSeries:stack:nanInSeries');
Cs(2, 1, 9) = Inf;
tI = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs, GM = ts.GM, R = ts.R);
verifyError(testCase, @() tI.trendBreaks(Breaks = 2021), ...
    'shSeries:stack:nanInSeries');
ep = ts.epochs; ep(40) = NaN;
tE = shSeries(ts.Cs, Ss = ts.Ss, Epochs = ep, GM = ts.GM, R = ts.R);
verifyError(testCase, @() tE.trendBreaks(Breaks = 2021), ...
    'shSeries:trendBreaks:noEpoch');
t7 = randomSeries(2, 7);                          % 7 parameters, d2 = 0
verifyError(testCase, @() t7.trendBreaks(Breaks = 2020.2), ...
    'shSeries:trendBreaks:tooFewEpochs');
t8 = randomSeries(2, 8);                          % d2 = 1
out = t8.trendBreaks(Breaks = 2020.2);
verifyTrue(testCase, all(isfinite(out.pValueC(:))));
end

function testRemoveGIANoEpochID(testCase)
%TESTREMOVEGIANOEPOCHID N-018, numerics review 9.3.1: T0 = mean(epochs)
%   was NaN when one epoch was NaN (a state the constructor keeps), so
%   all 24 epochs came out NaN. A non-finite epoch is refused.
ts = randomSeries(3, 24);
ep = ts.epochs; ep(24) = NaN;
t2 = shSeries(ts.Cs, Ss = ts.Ss, Epochs = ep, GM = ts.GM, R = ts.R);
gia = randomField(3, 2020);
verifyError(testCase, @() t2.removeGIA(gia), 'shSeries:removeGIA:noEpoch');
verifyError(testCase, @() t2.removeGIA(gia, T0 = 2020), ...
    'shSeries:removeGIA:noEpoch');
end

function testStackCheckRefusesInf(testCase)
%TESTSTACKCHECKREFUSESINF R-010, numerics review 9.3.1: the shared stack
%   check tested isnan only, so an Inf coefficient passed climatology and
%   came back as NaN components without an error. Inf is refused like
%   NaN by every method behind the check.
ts = randomSeries(2, 36);
Cs = ts.Cs; Cs(2, 1, 10) = Inf;
t2 = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs, GM = ts.GM, R = ts.R);
verifyError(testCase, @() t2.climatology(), 'shSeries:stack:nanInSeries');
verifyError(testCase, @() t2.destripe(), 'shSeries:stack:nanInSeries');
verifyError(testCase, @() t2.gaussian(300), 'shSeries:stack:nanInSeries');
end

function testKalmanFilterBadRAndNotFiniteIDs(testCase)
%TESTKALMANFILTERBADRANDNOTFINITEIDS R-004, numerics review 9.3.1: a
%   negative variance in R was accepted (filtered variance 9 above a prior
%   of 1.33), and Inf or NaN spread NaN through every later epoch. R must
%   be finite with a non-negative diagonal, l (solution mode) and N, b
%   (neq mode) finite; a gap stays an empty record.
P = 3;
model = struct('Phi', {{0.5 * eye(P)}}, 'Q', eye(P), ...
    'Sigma0', eye(P) / 0.75, 'order', 1, 'P', P, 'specRadius', 0.5);
mk = @(l, R) struct('l', l, 'R', R, 'N', [], 'b', []);
rng(27);
l = randn(P, 1);
verifyError(testCase, @() shLowLevel.kalmanFilter(model, mk(l, [1; -1; 1])), ...
    'shLowLevel:kalmanFilter:badR');
verifyError(testCase, @() shLowLevel.kalmanFilter(model, mk(l, [1; Inf; 1])), ...
    'shLowLevel:kalmanFilter:badR');
verifyError(testCase, @() shLowLevel.kalmanFilter(model, mk(l, NaN(P))), ...
    'shLowLevel:kalmanFilter:badR');
verifyError(testCase, @() shLowLevel.kalmanFilter(model, mk([l(1:2); NaN], ...
    ones(P, 1))), 'shLowLevel:kalmanFilter:notFinite');
neq = struct('l', [], 'R', [], 'N', eye(P), 'b', [1; NaN; 0]);
verifyError(testCase, @() shLowLevel.kalmanFilter(model, neq), ...
    'shLowLevel:kalmanFilter:notFinite');
neq.b = zeros(P, 1); neq.N(2, 2) = Inf;
verifyError(testCase, @() shLowLevel.kalmanFilter(model, neq), ...
    'shLowLevel:kalmanFilter:notFinite');
f = shLowLevel.kalmanFilter(model, mk(l, [1; 0; 1]));   % a zero variance is valid
verifyTrue(testCase, all(isfinite(f.xf(:))));
end

function testDeformationAndFingerprintBadLoveNumbersIDs(testCase)
%TESTDEFORMATIONANDFINGERPRINTBADLOVENUMBERSIDS R-001, numerics review
%   9.3.1: CM-frame Love numbers (k1 = -1) made 1+kn = 0 and returned a
%   100 % NaN field from shSynthesisDeformation and seaLevelFingerprint.
%   Oracle: kernelFactors' contract, refuse with badLoveNumbers. A degree
%   below Nmin is zeroed by shSynthesisDeformation, so k1 = -1 with
%   Nmin = 2 still runs.
L = 10;
rng(28);
C = tril(randn(L + 1)) * 1e-10; S = tril(randn(L + 1), -1) * 1e-10;
kn = -0.3 ./ (1:L+1)'; kn(1) = 0; kn(2) = -1;
hn = -ones(L + 1, 1); ln = 0.1 * ones(L + 1, 1);
verifyError(testCase, @() shLowLevel.shSynthesisDeformation(C, S, 6378136.3, ...
    -60:30:60, 0:90:270, kn = kn, hn = hn, ln = ln), ...
    'shLowLevel:shSynthesisDeformation:badLoveNumbers');
kI = kn; kI(5) = Inf; kI(2) = 0;
verifyError(testCase, @() shLowLevel.shSynthesisDeformation(C, S, 6378136.3, ...
    -60:30:60, 0:90:270, kn = kI, hn = hn, ln = ln), ...
    'shLowLevel:shSynthesisDeformation:badLoveNumbers');
up = shLowLevel.shSynthesisDeformation(C, S, 6378136.3, -60:30:60, 0:90:270, ...
    kn = kn, hn = hn, ln = ln, Nmin = 2);
verifyTrue(testCase, all(isfinite(up(:))));
L = 8;
idx = shLowLevel.shIndex(L, Nmin = 0);
kn = -0.3 ./ (1:L+1)'; kn(1) = 0; kn(2) = -1;
verifyError(testCase, @() shLowLevel.seaLevelFingerprint( ...
    @(la, lo) -100 * double(la > 50), @(la, lo) double(la < 0), idx, ...
    kn = kn, hn = -ones(L + 1, 1)), 'shLowLevel:seaLevelFingerprint:badLoveNumbers');
end

function testShDestripeOptionValidation(testCase)
%TESTSHDESTRIPEOPTIONVALIDATION R-006, numerics review 9.3.1: MinOrder
%   5.5 or NaN filtered nothing, and WindowLength 0 or -3 was accepted.
%   MinOrder and PolyOrder are non-negative integers, WindowLength a
%   positive integer.
C = tril(ones(11)); S = tril(ones(11), -1);
verifyError(testCase, @() shLowLevel.shDestripe(C, S, MinOrder = 5.5), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, MinOrder = NaN), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, MinOrder = -1), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, PolyOrder = 2.5), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, WindowLength = 0), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, WindowLength = -3), ...
    'shLowLevel:options:badRange');
verifyError(testCase, @() shLowLevel.shDestripe(C, S, WindowLength = 6.5), ...
    'shLowLevel:options:badRange');
end

function testBuildCondFunBadGridID(testCase)
%TESTBUILDCONDFUNBADGRIDID R-006, numerics review 9.3.1: NLat < Lmax+1
%   broke the exact inverse quadrature (identity error 2.35) silently.
%   NLat >= Lmax+1 and NLon >= 2*Lmax+1 are required; at the minimum
%   NLon = 2*Lmax+1 the conditioner is still the identity (tolerance as
%   testCondFunIdentityAtInf: 3x the measured 4.6e-15 of max|C|).
idx = shLowLevel.shIndex(6);
kn = -0.3 * ones(idx.Lmax + 1, 1);
verifyError(testCase, @() shLowLevel.buildCondFun(idx, kn = kn, NLat = 6), ...
    'shLowLevel:buildCondFun:badGrid');
verifyError(testCase, @() shLowLevel.buildCondFun(idx, kn = kn, NLon = 12), ...
    'shLowLevel:buildCondFun:badGrid');
cf = shLowLevel.buildCondFun(idx, kn = kn, NLat = 7, NLon = 13);
rng(29);
A = randn(idx.P, 2 * idx.P);
C = A * A.' / (2 * idx.P);
verifyEqual(testCase, cf(C), (C + C.') / 2, AbsTol = 1.4e-14 * max(abs(C(:))));
end

function testReadDDKOptionAndHeaderValidation(testCase)
%TESTREADDDKOPTIONANDHEADERVALIDATION R-006, numerics review 9.3.1: Nmax
%   NaN kept no block, an ASCII header with n1 > n2 was read as an empty
%   block, and "DDK9" was looked up as a file (fileNotFound). Nmax is a
%   non-negative integer, n1 <= n2 is required (badLine), and a DDK name
%   outside 1..8 is badSource.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d));
f = fullfile(d, 'ok.txt');
drvAWriteText(f, sprintf('block 2 0 2 3\n1 0\n0 1\n'));
verifyEqual(testCase, shLowLevel.readDDK(f, Nmax = NaN), shLowLevel.readDDK(f));
verifyError(testCase, @() shLowLevel.readDDK(f, Nmax = 2.5), ...
    'shLowLevel:options:badValue');
verifyError(testCase, @() shLowLevel.readDDK(f, Nmax = -1), ...
    'shLowLevel:options:badValue');
W = shLowLevel.readDDK(f, Nmax = 2);
verifyEqual(testCase, W.nmax, 2);
fb = fullfile(d, 'rev.txt');
drvAWriteText(fb, sprintf('block 2 0 4 2\n1\n'));
verifyError(testCase, @() shLowLevel.readDDK(fb), 'shLowLevel:readDDK:badLine');
fh = fullfile(d, 'frac.txt');
drvAWriteText(fh, sprintf('block 2 0 2.5 3\n1\n'));
verifyError(testCase, @() shLowLevel.readDDK(fh), 'shLowLevel:readDDK:badLine');
verifyError(testCase, @() shLowLevel.readDDK("DDK9"), 'shLowLevel:readDDK:badSource');
verifyError(testCase, @() shLowLevel.readDDK('ddk0'), 'shLowLevel:readDDK:badSource');
end

function testSeriesMinusConstantsMismatchID(testCase)
%TESTSERIESMINUSCONSTANTSMISMATCHID N-012, numerics review 9.3.1: series
%   minus never compared GM/R, although shCoefficients.minus refuses the
%   same pair (R .3 against .46: ITSG against EIGEN-6C4, 5.3 mm EWH).
%   Oracle: the class's own rule, refused with constantsMismatch; the
%   documented conversion (toReference) makes the call run. restore and
%   removeGIA convert instead (ruled 2026-12-04; testCorrectness).
rng(30);
C = tril(randn(7)) * 1e-10; S = tril(randn(7), -1) * 1e-10;
g = shCoefficients(C, S, R = 6378136.3, Epoch = 2010);
st = shCoefficients(C, S, R = 6378136.46);
verifyError(testCase, @() g - st, 'shCoefficients:operands:constantsMismatch');
ts = shSeries(g);
verifyError(testCase, @() ts - st, 'shSeries:minus:constantsMismatch');
d = ts - st.toReference(GM = ts.GM, R = ts.R);
verifyEqual(testCase, d.nEpochs, 1);
b = shSeries(shCoefficients(C, S, R = 6378137.0, Epoch = 2010));
verifyError(testCase, @() ts - b, 'shSeries:minus:constantsMismatch');
end

function testGMToleranceIsOnePartIn1e12(testCase)
%TESTGMTOLERANCEISONEPARTIN1E12 N-013, numerics review 9.3.1: a GM
%   tolerance of 1e-9 relative let 3.986004415e14 against 3.986004418e14
%   (7.5e-10, GRACE against WGS84/EGM96) through; its exact rescale moves
%   C00 by 7.5e-10, 4.8 mm of geoid. The tolerance is 1e-12 in
%   shCoefficients' arithmetic and in the shSeries constructor; a
%   difference of 1e-13 (one rounding of a printed GM) still combines.
C = eye(3); S = zeros(3);
a = shCoefficients(C, S, GM = 3.986004415e14, Epoch = 2010);
b = shCoefficients(C, S, GM = 3.986004418e14, Epoch = 2010);
verifyError(testCase, @() a - b, 'shCoefficients:operands:constantsMismatch');
verifyError(testCase, @() a + b, 'shCoefficients:operands:constantsMismatch');
verifyError(testCase, @() shSeries([a; b]), 'shSeries:shSeries:constantsMismatch');
c = shCoefficients(C, S, GM = 3.986004415e14 * (1 + 1e-13), Epoch = 2010);
ac = a + c;
verifyEqual(testCase, ac.nmax, 2);
tsAC = shSeries([a; c]);
verifyEqual(testCase, tsAC.nEpochs, 2);
end

function h = sha256OfFile(f)
% the SHA-256 of a file, lower-case hex (base MATLAB's Java); bytes are
% reinterpreted as int8, never converted (a conversion saturates >127)
fid = fopen(f, 'r');
b = fread(fid, Inf, '*uint8');
fclose(fid);
md = java.security.MessageDigest.getInstance('SHA-256');
if ~isempty(b), md.update(typecast(b(:), 'int8')); end
d = typecast(md.digest(), 'uint8');
h = string(lower(reshape(dec2hex(d, 2)', 1, [])));
end

function S = fixtureList(testCase)
%FIXTURELIST tests/data/SOURCES.json, decoded; files always a struct array.
p = fullfile(testCase.TestData.root, 'tests', 'data', 'SOURCES.json');
assertTrue(testCase, isfile(p), 'tests/data/SOURCES.json is missing');
% read as UTF-8 by fopen, which every supported release has (R2021a+)
fid = fopen(p, 'r', 'n', 'UTF-8');
txt = fread(fid, '*char')';
fclose(fid);
S = jsondecode(txt);
assertTrue(testCase, isfield(S, 'schema') && isfield(S, 'files') && ...
    isstruct(S.files), 'SOURCES.json needs schema and a files array');
end

function f = fixtureListFiles(testCase)
%FIXTURELISTFILES Every excerpt name the record carries, as a row.
S = fixtureList(testCase);
f = string({S.files.file});
end

function code = toolCode(testCase)
%TOOLCODE The code lines of every tools/**/*.m, comment lines dropped: a
%   tool that reads a fixture is a reason to list it (6.0.4).
d = dir(fullfile(testCase.TestData.root, 'tools', '**', '*.m'));
parts = strings(numel(d), 1);
for k = 1:numel(d)
    L = string(splitlines(fileread(fullfile(d(k).folder, d(k).name))));
    parts(k) = strjoin(L(~startsWith(strtrim(L), "%")), newline);
end
code = strjoin(parts, newline);
end

function code = suiteCode(testCase)
%SUITECODE The code lines of every tests/*.m, comment lines dropped, so a
%   name merely mentioned in prose - in this section, for one - does not
%   count as a suite reading it.
d = dir(fullfile(testCase.TestData.root, 'tests', '*.m'));
parts = strings(numel(d), 1);
for k = 1:numel(d)
    L = string(splitlines(fileread(fullfile(d(k).folder, d(k).name))));
    parts(k) = strjoin(L(~startsWith(strtrim(L), "%")), newline);
end
code = strjoin(parts, newline);
end

function names = fixtureNamesOpened(testCase)
%FIXTURENAMESOPENED Literal file names joined to the fixture folder.
%   Scoped per function, because a variable named d is the fixture folder
%   in one test and a temporary folder in the next. A name built at run
%   time, or a wildcard, is not a literal and is not seen.
dirExpr = ["shxTestDataDir\(\)" "\w+\.TestData\.dataDir"];
bodies = regexp(suiteCode(testCase), '\n(?=function\>)', 'split');
found = cell(numel(bodies), 1);
for k = 1:numel(bodies)
    v = regexp(bodies(k), "^\s*(\w+)\s*=\s*(?:" + strjoin(dirExpr, "|") + ...
        ")\s*;", 'tokens', 'lineanchors');
    alts = [dirExpr string([v{:}])];
    t = regexp(bodies(k), "fullfile\(\s*(?:" + strjoin(alts, "|") + ...
        ")\s*,\s*(?:\.\.\.[^\n]*\n\s*)?['""]([^'""*]+\.[^'""*]+)['""]", 'tokens');
    found{k} = string([t{:}]);
end
names = unique([strings(1, 0) found{:}]);
end

% ------------------------------------- WP27: one name per quantity (10.5.0)

function testWP27GaussianRadiusKm(testCase)
% A-001: shGaussianWeights/shGaussianFilter R [km] -> RadiusKm. Since 11.0.0
% R is removed; it is a prefix of RadiusKm, so it raises removedName.
verifyEqual(testCase, shLowLevel.shGaussianWeights(60, 400, RadiusKm = 6378.1363), ...
    shLowLevel.shGaussianWeights(60, 400));
verifyError(testCase, @() shLowLevel.shGaussianWeights(60, 400, R = 6371), ...
    'shLowLevel:shGaussianWeights:removedName');
C = randn(31); S = randn(31);
[Cn, Sn, Wfn] = shLowLevel.shGaussianFilter(C, S, 300, RadiusKm = 6371);
verifyEqual(testCase, Wfn, shLowLevel.shGaussianWeights(30, 300, RadiusKm = 6371));
verifyEqual(testCase, {Cn, Sn}, {C .* Wfn, S .* Wfn});
verifyError(testCase, @() shLowLevel.shGaussianFilter(C, S, 300, R = 6371), ...
    'shLowLevel:shGaussianFilter:removedName');
[Cd, ~, Wd] = shLowLevel.shGaussianFilter(C, S, 300);
verifyEqual(testCase, Wd, shLowLevel.shGaussianWeights(30, 300));
verifyEqual(testCase, Cd, C .* Wd);
end

function testWP27RhoWaterRhoEarth(testCase)
% A-002: rho_water -> RhoWater, rho_ave -> RhoEarth in every +shLowLevel
% declaration. Since 11.0.0 the old names are removed: MATLAB refuses them.
L = 8; kn = -0.05 * ones(L + 1, 1); kn(1) = 0; hn = -0.3 * ones(L + 1, 1);
GM = 3.986004415e14; R = 6378136.3;
C = 1e-9 * randn(L + 1); S = 1e-9 * randn(L + 1); C(1) = 0; S(:, 1) = 0;
lat = -60:30:60; lon = 0:45:315;
id = 'shLowLevel:options:unknownName';   % 14.0.0: the engine names the unknown option
% kernelFactors: the new names reach the kernel
kNew = shLowLevel.kernelFactors('ewh', L, GM, R, kn = kn, RhoEarth = 5500, RhoWater = 1025);
verifyNotEqual(testCase, kNew, shLowLevel.kernelFactors('ewh', L, GM, R, kn = kn));
verifyError(testCase, @() shLowLevel.kernelFactors('ewh', L, GM, R, kn = kn, ...
    rho_ave = 5500), id);
verifyError(testCase, @() shLowLevel.kernelFactors('ewh', L, GM, R, kn = kn, ...
    rho_water = 1025), id);
% shSynthesis
gNew = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = 'ewh', kn = kn, ...
    RhoEarth = 5500, RhoWater = 1025);
verifyNotEqual(testCase, gNew, shLowLevel.shSynthesis(C, S, GM, R, lat, lon, ...
    Quantity = 'ewh', kn = kn));
verifyError(testCase, @() shLowLevel.shSynthesis(C, S, GM, R, lat, lon, ...
    Quantity = 'ewh', kn = kn, rho_ave = 5500, rho_water = 1025), id);
% shSynthesisGradient
shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, Quantity = "ewh", ...
    kn = kn, RhoEarth = 5500, RhoWater = 1025);
verifyError(testCase, @() shLowLevel.shSynthesisGradient(C, S, GM, R, lat, ...
    lon, Quantity = "ewh", kn = kn, rho_ave = 5500, rho_water = 1025), id);
% shAnalysisGrid
latG = linspace(-85, 85, 18); lonG = 0:10:350;
grid = shLowLevel.shSynthesis(C, S, GM, R, latG, lonG, Quantity = 'ewh', kn = kn);
shLowLevel.shAnalysisGrid(grid, latG, lonG, L, Quantity = 'ewh', kn = kn, ...
    RhoEarth = 5500, RhoWater = 1025);
verifyError(testCase, @() shLowLevel.shAnalysisGrid(grid, latG, lonG, L, ...
    Quantity = 'ewh', kn = kn, rho_ave = 5500, rho_water = 1025), id);
% seaLevelFingerprint
idx = shLowLevel.shIndex(L, Nmin = 0);
ocean = @(la, lo) double(abs(la) < 40);
land = @(la, lo) -100 * double(la > 60);
shLowLevel.seaLevelFingerprint(land, ocean, idx, kn = kn, hn = hn, ...
    RhoEarth = 5500, RhoWater = 1025);
verifyError(testCase, @() shLowLevel.seaLevelFingerprint(land, ocean, idx, ...
    kn = kn, hn = hn, rho_ave = 5500, rho_water = 1025), id);
end

function testWP27BprGravity(testCase)
% A-002: bprCompare G -> Gravity. Since 11.0.0 G is removed; it is a prefix
% of Gravity, so it raises removedName.
t = (2003:1/12:2006)';
obp.lat = (-10:5:10)'; obp.lon = (0:5:20)'; obp.epochs = t;
obp.grid = repmat(reshape(sin(2 * pi * t), 1, 1, []), 5, 5, 1) + ...
    0.01 * reshape(cos(5 * t), 1, 1, []);
st = struct('lat', 1, 'lon', 6, 'epochs', t, 'value', 0.9 * sin(2 * pi * t) + 0.05 * cos(3 * t));
rN = shLowLevel.bprCompare(obp, st, Gravity = 9.81);
verifyNotEqual(testCase, rN, shLowLevel.bprCompare(obp, st, Gravity = 9.7));
verifyError(testCase, @() shLowLevel.bprCompare(obp, st, G = 9.81), ...
    'shLowLevel:bprCompare:removedName');
end

function testWP27NormalFieldEllipsoidNames(testCase)
% A-003: normalFieldCS a/f/omega -> SemiMajorAxis/Flattening/AngularVelocity.
% Since 11.0.0 a and f (prefixes) raise removedName, omega is refused by MATLAB.
[~, iN] = shLowLevel.normalFieldCS(8, SemiMajorAxis = 6378136, ...
    Flattening = 1/298.25, AngularVelocity = 7.2921e-5);
verifyEqual(testCase, [iN.a, iN.f, iN.omega], [6378136, 1/298.25, 7.2921e-5]);
verifyError(testCase, @() shLowLevel.normalFieldCS(8, a = 6378136), ...
    'shLowLevel:normalFieldCS:removedName');
verifyError(testCase, @() shLowLevel.normalFieldCS(8, f = 1/298.25), ...
    'shLowLevel:normalFieldCS:removedName');
verifyError(testCase, @() shLowLevel.normalFieldCS(8, omega = 7.2921e-5), ...
    'shLowLevel:options:unknownName');
% NaN still means "the System's value"
[C0, i0] = shLowLevel.normalFieldCS(8, SemiMajorAxis = NaN);
[CD, iD] = shLowLevel.normalFieldCS(8);
verifyEqual(testCase, {C0, i0}, {CD, iD});
end

function testWP27DesignFilterKaulaRMS(testCase)
% A-004: designFilter Kaula -> KaulaRMS. Since 11.0.0 Kaula is removed; it is
% a prefix of KaulaRMS, so it raises removedName.
sc = 1e-11 * ones(11); sc(:, 1) = 1e-11;
[WN, iN] = shLowLevel.designFilter(sc, sc, KaulaRMS = 1e-6);
[W2, i2] = shLowLevel.designFilter(sc, sc, KaulaRMS = 1e-5);
verifyNotEqual(testCase, {WN, iN}, {W2, i2});
verifyError(testCase, @() shLowLevel.designFilter(sc, sc, Kaula = 1e-6), ...
    'shLowLevel:designFilter:removedName');
end

function testWP27SynthesisPointsQuantity(testCase)
% A-005: synthesisPoints Quantity "disturbance"/"anomaly" -> "gravity_*".
% Since 11.0.0 the short values are no longer members of the set.
C = zeros(5); S = zeros(5); C(3, 1) = -4.84165e-4; C(4, 2) = 2e-6; S(5, 3) = 1e-6;
GM = 3.986004415e14; R = 6378136.3;
la = [10; -20; 45]; lo = [100; 200; 300]; r = R + [0; 450e3; 1e3];
for q = ["disturbance", "anomaly"]
    for m = ["direct", "clenshaw"]
        vN = shLowLevel.synthesisPoints(C, S, GM, R, la, lo, r, ...
            Quantity = "gravity_" + q, Method = m);
        verifySize(testCase, vN, [3 1]);
        verifyError(testCase, @() shLowLevel.synthesisPoints(C, S, GM, R, la, lo, ...
            r, Quantity = q, Method = m), 'shLowLevel:options:notAllowed');
    end
end
end

function testWP27ReadSINEXIdx(testCase)
% A-006: readSINEX Index -> Idx. Since 11.0.0 Index is refused by MATLAB.
f = [tempname '.snx'];
cl = onCleanup(@() delete(f));
fid = fopen(f, 'w');
fprintf(fid, '%%=SNX 2.02\n+SOLUTION/ESTIMATE\n');
fprintf(fid, '  1 CN 2 0 X A 1 -4.84e-04 1.0e-11\n');
fprintf(fid, '  2 CN 2 1 X A 1 1.0e-10 2.0e-11\n');
fprintf(fid, '  3 SN 2 1 X A 1 2.0e-10 3.0e-11\n');
fprintf(fid, '-SOLUTION/ESTIMATE\n');
fclose(fid);
idx = struct('n', [2; 2; 2], 'm', [1; 0; 1], 'cs', [1; 0; 0], 'P', 3);
for only = ["all", "estimate"]
    sN = shLowLevel.readSINEX(f, Idx = idx, Only = only);
    verifyEqual(testCase, sN.x, [2.0e-10; -4.84e-04; 1.0e-10]);   % IDX order
    verifyError(testCase, @() shLowLevel.readSINEX(f, Index = idx, Only = only), ...
        'shLowLevel:options:unknownName');
end
end

function testWP27NeqCombineReturnCov(testCase)
% A-007: neqCombine Covariance (logical) -> ReturnCov. Since 11.0.0
% Covariance is refused by MATLAB.
A = [4 1; 1 3]; B = [5 0.5; 0.5 2];
neqs = [struct('N', A, 'b', [1; 2]), struct('N', B, 'b', [0.5; 1])];
[~, oN] = shLowLevel.neqCombine(neqs, Weights = [1; 2], ReturnCov = true);
verifyTrue(testCase, isfield(oN, 'Cx'));
verifyError(testCase, @() shLowLevel.neqCombine(neqs, Weights = [1; 2], ...
    Covariance = true), 'shLowLevel:options:unknownName');
end

function testWP27BackgroundErrorCovShrinkage(testCase)
% A-008: backgroundErrorCov Shrink -> Shrinkage. Since 11.0.0 Shrink is
% removed; it is a prefix of Shrinkage, so it raises removedName.
rng(7);
T = 6; n1 = 4;
ts = cell(1, 2);
for j = 1:2
    Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
    for k = 1:T
        Cs(:, :, k) = tril(randn(n1)) * 1e-10;
        q = tril(randn(n1)) * 1e-10; q(:, 1) = 0;
        Ss(:, :, k) = q;
    end
    ts{j} = shSeries(Cs, Ss = Ss, Epochs = 2005 + ((1:T)' - 0.5) / 12);
end
tsA = ts{1}; tsB = ts{2};
[CN, iN] = shLowLevel.backgroundErrorCov(tsA, tsB, Shrinkage = 0.2);
[C0, i0] = shLowLevel.backgroundErrorCov(tsA, tsB, Shrinkage = 0);
verifyNotEqual(testCase, {CN, iN}, {C0, i0});
verifyError(testCase, @() shLowLevel.backgroundErrorCov(tsA, tsB, Shrink = 0.2), ...
    'shLowLevel:backgroundErrorCov:removedName');
end

function testWP27Minus2LogLik(testCase)
%TESTWP27MINUS2LOGLIK A-009: kalmanFilter and regionalKalman return
%   minus2LogLik; the deprecated negLogLik was removed in 11.0.0.
rng(2701);
P = 3; T = 8;
model = struct('Phi', {{0.8 * eye(P)}}, 'Q', 0.1 * eye(P), ...
    'Sigma0', eye(P), 'order', 1, 'P', P, 'specRadius', 0.8);
obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, T);
for t = [1:3, 5:T]                                 % epoch 4 is a gap
    obs(t).l = randn(P, 1);
    obs(t).R = 0.5 * ones(P, 1);
end
f = shLowLevel.kalmanFilter(model, obs, Likelihood = true);
verifySize(testCase, f.minus2LogLik, [1 T]);
verifyFalse(testCase, isfield(f, 'negLogLik'));
f0 = shLowLevel.kalmanFilter(model, obs);
verifyEmpty(testCase, f0.minus2LogLik);
verifyFalse(testCase, isfield(f0, 'negLogLik'));
% regionalKalman: an SH basis at nmax 2 (P = 6 without degrees 0, 1)
idx = shLowLevel.shIndex(2);
Pk = idx.P;
tsm = vecSeriesWP27(1e-10 * cumsum(randn(Pk, 60), 2) / 10, ...
    1990 + ((1:60)' - 0.5) / 12, idx, []);
tsObs = vecSeriesWP27(1e-10 * randn(Pk, 24), 2005 + ((1:24)' - 0.5) / 12, ...
    idx, 1e-11 * ones(Pk, 1));
B = shLowLevel.regionalBasis(idx, [], Type = "sh");
[~, out] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, ...
    Climatology = false);
verifyTrue(testCase, isscalar(out.minus2LogLik) && isfinite(out.minus2LogLik));
verifyFalse(testCase, isfield(out, 'negLogLik'));
end

function testWP27ReadTN13Fields(testCase)
%TESTWP27READTN13FIELDS A-010/A-011: readTN13 returns epochStart, epochStop,
%   epochs, sigmaC10, sigmaC11, sigmaS11; the deprecated t0, t1, epoch,
%   sigC10, sigC11, sigS11 were removed in 11.0.0.
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
fn = fullfile(d, 'TN-13_TEST.txt');
fid = fopen(fn, 'w');
fprintf(fid, 'header line\n');
fprintf(fid, ['GRCOF2 1 0  1.0e-10  0.0      1.1e-11 0.0      ' ...
    '20050101.0000 20050131.2359\n']);
fprintf(fid, ['GRCOF2 1 1  2.0e-10  3.0e-10  1.2e-11 1.3e-11  ' ...
    '20050101.0000 20050131.2359\n']);
fprintf(fid, ['GRCOF2 1 0  4.0e-10  0.0      1.4e-11 0.0      ' ...
    '20050201.0000 20050228.2359\n']);
fprintf(fid, ['GRCOF2 1 1  5.0e-10  6.0e-10  1.5e-11 1.6e-11  ' ...
    '20050201.0000 20050228.2359\n']);
fclose(fid);
tn = shLowLevel.readTN13(fn);
verifyTrue(testCase, all(tn.epochStart < tn.epochs & tn.epochs < tn.epochStop));
verifyEqual(testCase, tn.sigmaC10, [1.1e-11; 1.4e-11]);
verifyEqual(testCase, tn.sigmaC11, [1.2e-11; 1.5e-11]);
verifyEqual(testCase, tn.sigmaS11, [1.3e-11; 1.6e-11]);
old = ["t0", "t1", "epoch", "sigC10", "sigC11", "sigS11"];
verifyFalse(testCase, any(isfield(tn, old)), 'a removed field is still written');
end

function testWP27EpochsVectorFields(testCase)
%TESTWP27EPOCHSVECTORFIELDS A-011: readTN14 and readMascon return the
%   epoch vector as epochs, and readMascon the path read as file; the
%   deprecated epoch and name were removed in 11.0.0.
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
fn = fullfile(d, 'TN-14_TEST.txt');
fid = fopen(fn, 'w');
fprintf(fid, 'header\n');
fprintf(fid, ['53371.0 2005.0000 -4.8416e-04 1.0 0.5 9.57e-07 2.0 0.6 ' ...
    '53401.0 2005.0822\n']);
fprintf(fid, ['53402.0 2005.0849 -4.8417e-04 1.1 0.5 NaN NaN NaN ' ...
    '53429.0 2005.1589\n']);
fclose(fid);
tn = shLowLevel.readTN14(fn);
verifySize(testCase, tn.epochs, [2 1]);
verifyFalse(testCase, isfield(tn, 'epoch'));
nc = fullfile(d, 'mascon_test.nc');
lat = (-60:30:60)'; lon = (15:30:345)'; tDays = [1095.5; 1125.0; 1154.5];
nccreate(nc, 'lat', Dimensions = {'lat', numel(lat)});
nccreate(nc, 'lon', Dimensions = {'lon', numel(lon)});
nccreate(nc, 'time', Dimensions = {'time', numel(tDays)});
nccreate(nc, 'lwe_thickness', Dimensions = {'lon', numel(lon), 'lat', ...
    numel(lat), 'time', numel(tDays)});
ncwrite(nc, 'lat', lat); ncwrite(nc, 'lon', lon); ncwrite(nc, 'time', tDays);
ncwriteatt(nc, 'time', 'units', 'days since 2002-01-01');
ncwrite(nc, 'lwe_thickness', reshape(1:numel(lon) * numel(lat) * 3, ...
    numel(lon), numel(lat), 3));
ncwriteatt(nc, 'lwe_thickness', 'units', 'cm');
mas = shLowLevel.readMascon(nc);
verifySize(testCase, mas.epochs, [3 1]);
verifyEqual(testCase, mas.file, string(nc));
verifyFalse(testCase, any(isfield(mas, ["epoch", "name"])));
end

function testWP27FileFields(testCase)
%TESTWP27FILEFIELDS A-011: readLoveNumbers' info.file is the path of the
%   file read; the deprecated info.source was removed in 11.0.0.
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
fn = fullfile(d, 'love_test.txt');
writematrix([(0:4)', [0; 0.02; -0.3; -0.19; -0.13]], fn, Delimiter = ' ', ...
    FileType = 'text');
[LN, info] = shLowLevel.readLoveNumbers(fn);
verifyEqual(testCase, info.file, string(fn));
verifyFalse(testCase, isfield(info, 'source'));
verifyEqual(testCase, LN.n, (0:4)');
end

function testWP27GridScalingNEpochs(testCase)
%TESTWP27GRIDSCALINGNEPOCHS A-011: gridScaling's info.nEpochs is the count
%   of epochs regressed; the deprecated info.epochs was removed in 11.0.0.
ws = warning('off', 'shLowLevel:leakageCorrect:unregularised');
cw = onCleanup(@() warning(ws));
lat = (-87.5:5:87.5)'; lon = (2.5:5:357.5)';
[LO, LA] = meshgrid(lon, lat);
blob = exp(-((LA - 45).^2 + (LO - 90).^2) / 200);
model = blob .* reshape(1 + 0.4 * sin(2 * pi * (0:11) / 12), 1, 1, []);
[~, info] = shLowLevel.gridScaling(model, lat, lon, Filter = "gauss500", ...
    Nmax = 20, Quiet = true);
verifyEqual(testCase, info.nEpochs, 12);
verifyFalse(testCase, isfield(info, 'epochs'));
end

function testWP27AnnualAmpPhaseDay(testCase)
%TESTWP27ANNUALAMPPHASEDAY A-012: seaLevelBudget's annualPhaseDay is the
%   day of year of the maximum of a synthetic sinusoid of known peak day
%   (fraction of the year times 365.25, counted from 0 at the start of the
%   year); the formula twsChain applies to its phase [rad] gives the same
%   day. The deprecated annualPhase was removed in 11.0.0.
t = 2005 + ((1:144)' - 0.5) / 12;
for peakDay = [40.25, 200.5, 350]
    sl = 3 * cos(2 * pi * (t - peakDay / 365.25));      % peak at peakDay
    mass = struct('epochs', t, 'value', sl + 0.5 * (t - 2010));
    steric = struct('epochs', t, 'value', zeros(size(t)));
    total = struct('epochs', t, 'value', mass.value + 0.1 * cos(4 * pi * t));
    rep = shLowLevel.seaLevelBudget(mass, total, steric);
    verifyFalse(testCase, isfield(rep, 'annualPhase'));
    verifyEqual(testCase, rep.annualPhaseDay(1), peakDay, AbsTol = 1e-9);
    verifyEqual(testCase, rep.annualAmp(1), 3, RelTol = 1e-12);
    % twsChain's conversion of its phase atan2(b, a) [rad], the fit of
    % a*cos(2*pi*t) + b*sin(2*pi*t) on the epochs themselves
    A = [ones(size(t)), t - mean(t), cos(2 * pi * t), sin(2 * pi * t), ...
        cos(4 * pi * t), sin(4 * pi * t)];
    x = A \ sl;
    phase = atan2(x(4), x(3));
    verifyEqual(testCase, mod(phase / (2 * pi) * 365.25, 365.25), peakDay, ...
        AbsTol = 1e-9);
end
end

function testWP27TwsChainAnnualFields(testCase)
%TESTWP27TWSCHAINANNUALFIELDS A-012: twsChain's annualPhaseDay is the
%   maximum of the annual term refitted independently from out.series (a
%   brute-force search over the year) and annualAmp its amplitude; the
%   deprecated amplitude and phase were removed in 11.0.0. Synthetic GSM-2
%   months of 2005 (the shipped GravIS tables cover them) with an annual
%   degree-0 term.
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
n1 = 7;
rng(2712);
lowS = tril(ones(n1), -1); lowS(:, 1) = 0;
first = [1 32 60 91 121 152 182 213 244 274 305 335];
last = [31 59 90 120 151 181 212 243 273 304 334 365];
for k = 1:12
    C = 1e-10 * tril(randn(n1));
    C(1, 1) = 1 + 1e-9 * cos(2 * pi * ((first(k) + last(k)) / 2 - 100) / 365);
    g = shCoefficients(C, 1e-10 * lowS .* randn(n1));
    g.write(fullfile(d, sprintf("GSM-2_2005%03d-2005%03d_TEST.gfc", ...
        first(k), last(k))), Sidecar = false);
end
out = shLowLevel.twsChain(d, kn = zeros(n1, 1), Filter = "none", ...
    Basins = "Elbe River", GridStep = 5, GIAFile = "", Quiet = true);
verifyFalse(testCase, any(isfield(out, ["amplitude", "phase"])));
ep = out.epochs;
A = [ones(size(ep)), ep - mean(ep), cos(2 * pi * ep), sin(2 * pi * ep), ...
    cos(4 * pi * ep), sin(4 * pi * ep)];
x = A \ out.series(1, :)';
frac = (0:1e-6:1 - 1e-6)';
[~, i] = max(x(3) * cos(2 * pi * frac) + x(4) * sin(2 * pi * frac));
verifyEqual(testCase, out.annualPhaseDay(1), frac(i) * 365.25, AbsTol = 1e-3);
verifyEqual(testCase, out.annualAmp(1), hypot(x(3), x(4)), RelTol = 1e-10);
end

function testWP27OceanChainAnnualAmp(testCase)
%TESTWP27OCEANCHAINANNUALAMP A-012: oceanChain returns annualAmp [mm]; the
%   deprecated ampAnnual was removed in 11.0.0.
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
nmax = 6; n1 = nmax + 1;
first = [1 32 60 91 121 152 182 213]; last = [31 59 90 120 151 181 212 243];
rng(2713);
lowS = tril(ones(n1), -1); lowS(:, 1) = 0;
for k = 1:numel(first)
    C = 1e-10 * k * tril(randn(n1)); C(1, 1) = 1;
    g = shCoefficients(C, 1e-10 * lowS .* randn(n1));
    g.write(fullfile(d, sprintf("GSM-2_2005%03d-2005%03d_TEST.gfc", ...
        first(k), last(k))), Sidecar = false);
end
out = shLowLevel.oceanChain(d, kn = zeros(n1, 1), OceanMask = @(la, lo) la < 0, ...
    GridStep = 10, CoastBufferKm = 0, Filter = "none", Quiet = true);
verifyFalse(testCase, isfield(out, 'ampAnnual'));
verifyTrue(testCase, isscalar(out.annualAmp) && isfinite(out.annualAmp));
end

function ts = vecSeriesWP27(X, ep, idx, sig)
%VECSERIESWP27 An shSeries from coefficient vectors X (P x T) in idx order.
T = size(X, 2);
n1 = idx.Lmax + 1;
Cs = zeros(n1, n1, T); Ss = Cs;
for t = 1:T
    [Cs(:, :, t), Ss(:, :, t)] = shLowLevel.csFromVec(X(:, t), idx);
end
if isempty(sig)
    ts = shSeries(Cs, Ss = Ss, Epochs = ep);
else
    [sC, sS] = shLowLevel.csFromVec(sig, idx);
    ts = shSeries(Cs, Ss = Ss, Epochs = ep, SigmaCs = repmat(sC, 1, 1, T), ...
        SigmaSs = repmat(sS, 1, 1, T));
end
end

function testWP27ClassRhoWaterRhoEarth(testCase)
%TESTWP27CLASSRHOWATERRHOEARTH A-002 on the classes: every shCoefficients
%   and shSeries method declaring RhoEarth/RhoWater forwards them to the
%   lane, and since 11.0.0 refuses rho_ave/rho_water (MATLAB's own error).
[g, ts, kn] = wp27ClassFixture();
lat = -60:30:60; lon = 0:45:315;
nv = {'RhoEarth', 5500, 'RhoWater', 1025};
id = 'shLowLevel:options:unknownName';   % 14.0.0: the engine names the unknown option
cases = {
    3, @(o) g.synthesis(lat, lon, 'Quantity', "ewh", 'kn', kn, o{:})
    2, @(o) g.gradient(lat, lon, 'Quantity', "ewh", 'kn', kn, o{:})
    1, @(o) g.toGrid(lat, lon, 'kn', kn, o{:})
    1, @(o) ts.toGrid(lat, lon, 'kn', kn, o{:})
    2, @(o) ts.gradient(lat, lon, 'Quantity', "ewh", 'kn', kn, o{:})
    };
for k = 1:size(cases, 1)
    [nout, f] = cases{k, :};
    outN = cell(1, nout); out0 = cell(1, nout);
    [outN{:}] = f(nv);
    [out0{:}] = f({});
    verifyNotEqual(testCase, outN, out0, func2str(f));
    verifyError(testCase, @() f({'rho_ave', 5500}), id);
    verifyError(testCase, @() f({'rho_water', 1025}), id);
end
% the static analysis
[LO, LA] = meshgrid(5:10:355, -85:10:85);
grid = cosd(LA) .* sind(LO) * 1e-3;
fa = @(o) shCoefficients.analysis(grid, -85:10:85, 5:10:355, 6, ...
    'Quantity', "ewh", 'kn', kn, o{:});
verifyNotEqual(testCase, fa(nv).C, fa({}).C);
verifyError(testCase, @() fa({'rho_ave', 5500, 'rho_water', 1025}), id);
% map validates its arguments before it needs geoMap
verifyError(testCase, @() g.map(lat, lon, kn = kn, rho_ave = 5500), id);
end

function testWP27ClassNormalFieldNames(testCase)
%TESTWP27CLASSNORMALFIELDNAMES A-003 on shCoefficients.subtractNormalField:
%   SemiMajorAxis/Flattening/AngularVelocity reach the lane; since 11.0.0
%   a and f (prefixes) raise removedName and omega is refused by MATLAB.
g = wp27ClassFixture();
opts = {'GM', 3.986004418e14, 'SemiMajorAxis', 6378136, ...
    'Flattening', 1/298.25, 'AngularVelocity', 7.2921e-5};
gN = g.subtractNormalField(opts{:});
verifyNotEqual(testCase, gN.C, g.subtractNormalField().C);
verifyError(testCase, @() g.subtractNormalField(a = 6378136), ...
    'shCoefficients:subtractNormalField:removedName');
verifyError(testCase, @() g.subtractNormalField(f = 1/298.25), ...
    'shCoefficients:subtractNormalField:removedName');
verifyError(testCase, @() g.subtractNormalField(omega = 7.2921e-5), ...
    'shLowLevel:options:unknownName');
end

function testWP27ClassDesignFilterKaulaRMS(testCase)
%TESTWP27CLASSDESIGNFILTERKAULARMS A-004 on shCoefficients.designFilter:
%   KaulaRMS reaches the lane; since 11.0.0 Kaula (a prefix) raises
%   removedName.
g = wp27ClassFixture();
[WN, iN] = g.designFilter(KaulaRMS = 1e-6);
[W2, i2] = g.designFilter(KaulaRMS = 1e-5);
verifyNotEqual(testCase, {WN, iN}, {W2, i2});
verifyError(testCase, @() g.designFilter(Kaula = 1e-6), ...
    'shCoefficients:designFilter:removedName');
end

function testWP27ClassIdxCov(testCase)
%TESTWP27CLASSIDXCOV A-006/A-007 on shCoefficients.errorMap (Cov, Idx) and
%   shCoefficients.vdkApply (Idx); since 11.0.0 Covariance and Index are
%   refused by MATLAB.
[g, ~, kn] = wp27ClassFixture();
lat = -60:30:60; lon = 0:45:315;
idx = shLowLevel.shIndex(g.nmax);
M = diag(shLowLevel.vecFromCS(g.sigmaC, g.sigmaS, idx) .^ 2) * 2;
sN = g.errorMap(lat, lon, Cov = M, Idx = idx, Quantity = "ewh", kn = kn);
verifyNotEqual(testCase, sN, g.errorMap(lat, lon, Quantity = "ewh", kn = kn));
id = 'shLowLevel:options:unknownName';   % 14.0.0: the engine names the unknown option
verifyError(testCase, @() g.errorMap(lat, lon, Covariance = M, Idx = idx, ...
    Quantity = "ewh", kn = kn), id);
verifyError(testCase, @() g.errorMap(lat, lon, Cov = M, Index = idx, ...
    Quantity = "ewh", kn = kn), id);
idx2 = shLowLevel.shIndex(g.nmax, Nmin = 3);
N = diag(1 ./ (1e-12 * idx2.n.^2).^2);
g.vdkApply(N, [1e-9, -2], Idx = idx2, Alpha = 1);
verifyError(testCase, @() g.vdkApply(N, [1e-9, -2], Index = idx2, Alpha = 1), id);
end

function testWP27ClassBackgroundErrorCovShrinkage(testCase)
%TESTWP27CLASSBACKGROUNDERRORCOVSHRINKAGE A-008 on
%   shSeries.backgroundErrorCov: Shrinkage reaches the lane; since 11.0.0
%   Shrink (a prefix) raises removedName.
[~, ts] = wp27ClassFixture();
tsB = ts.gaussian(300);
[CN, iN] = ts.backgroundErrorCov(tsB, Shrinkage = 0.2);
[CL, iL] = shLowLevel.backgroundErrorCov(ts, tsB, Shrinkage = 0.2);
verifyEqual(testCase, {CN, iN}, {CL, iL});
verifyError(testCase, @() ts.backgroundErrorCov(tsB, Shrink = 0.2), ...
    'shSeries:backgroundErrorCov:removedName');
end

function testWP27ClassDegree1TableFields(testCase)
%TESTWP27CLASSDEGREE1TABLEFIELDS A-010/A-011 in addDegree1 and applyTN14:
%   they read epochs/sigmaC10/sigmaC11/sigmaS11; since 11.0.0 a struct with
%   only the old fields fails with MATLAB's unknown-field error, and
%   estimateDegree1 emits only the new fields.
g = wp27ClassFixture();
new13 = struct('epochs', [2005.4; 2005.5], 'C10', [1e-10; 2e-10], ...
    'C11', [3e-10; 4e-10], 'S11', [5e-10; 6e-10], 'sigmaC10', [1e-11; 2e-11], ...
    'sigmaC11', [3e-11; 4e-11], 'sigmaS11', [5e-11; 6e-11]);
old13 = struct('epoch', new13.epochs, 'C10', new13.C10, 'C11', new13.C11, ...
    'S11', new13.S11, 'sigC10', new13.sigmaC10, 'sigC11', new13.sigmaC11, ...
    'sigS11', new13.sigmaS11);
gN = g.addDegree1(new13);
verifyEqual(testCase, gN.sigmaS(2, 2), 6e-11);
verifyError(testCase, @() g.addDegree1(old13), 'MATLAB:nonExistentField');
new14 = struct('epochs', [2005.4; 2005.5], 'C20', [-4.84e-4; -4.841e-4], ...
    'sigmaC20', [1e-11; 2e-11], 'C30', [NaN; 9.5e-7], 'sigmaC30', [NaN; 3e-11]);
old14 = rmfield(new14, 'epochs');
old14.epoch = new14.epochs;
tN = g.applyTN14(new14);
verifyEqual(testCase, tN.C(3, 1), -4.841e-4);
verifyError(testCase, @() g.applyTN14(old14), 'MATLAB:nonExistentField');
% estimateDegree1: only the new fields
lat = -89:4:89; lon = 0:4:356;
[LO, LA] = meshgrid(lon, lat);
kn = [0; 0.021; -0.3054; -0.1960; zeros(17, 1)];
ocean = ~(((LA > 10) & (LA < 70) & (LO > 250) & (LO < 350)) | ...
          ((LA > -40) & (LA < 30) & (LO > 10) & (LO < 60)));
[~, ts] = wp27ClassFixture();
d1 = shLowLevel.estimateDegree1(ts, ocean, kn = kn, LatDeg = lat, LonDeg = lon, ...
    OceanModel = zeros(numel(lat), numel(lon)));
verifyEqual(testCase, numel(d1.epochs), ts.nEpochs);
verifyTrue(testCase, all(isfield(d1, ["epochStart", "epochStop", "sigmaC10", ...
    "sigmaC11", "sigmaS11"])));
verifyFalse(testCase, any(isfield(d1, ["epoch", "t0", "t1", "sigC10", "sigC11", ...
    "sigS11"])));
end

function [g, ts, kn] = wp27ClassFixture()
%WP27CLASSFIXTURE A small deterministic field with sigmas, a 3-epoch
%   series of it, and load Love numbers for its degrees.
rng(2711);
nmax = 8; n1 = nmax + 1;
dec = 1 ./ ((0:nmax)' + 1) .^ 2;
C = tril(randn(n1) .* dec) * 1e-9; S = tril(randn(n1) .* dec) * 1e-9;
S(:, 1) = 0; C(1, 1) = 0;
sig = tril(1e-11 * ones(n1));
g = shCoefficients(C, S, SigmaC = sig, SigmaS = sig, Epoch = 2005.5);
ts = shSeries([g; shCoefficients(0.9 * C, 1.1 * S, SigmaC = sig, ...
    SigmaS = sig, Epoch = 2005.583); shCoefficients(1.2 * C, 0.8 * S, ...
    SigmaC = sig, SigmaS = sig, Epoch = 2005.667)]);
kn = [0; 0.021; -0.3054; -0.1960; -0.13 * ones(n1, 1)];
end


% ------------------------------- WP28: interface consistency (10.6.0)

function testWP28HydroExtremeIndexModeIsMethod(testCase)
%TESTWP28HYDROEXTREMEINDEXMODEISMETHOD A-016: Method selects the index; the
%   deprecated Mode was removed in 11.0.0 and is refused by MATLAB.
ep = 2003 + ((0:119)' + 0.5) / 12;
x = sin(2 * pi * ep) + 0.01 * (1:120)';
Z = cell(1, 3);
ms = ["DSI", "WSDI", "StorageDeficit"];
for k = 1:3
    Z{k} = shLowLevel.hydroExtremeIndex(x, ep, Method = ms(k));
    verifyError(testCase, @() shLowLevel.hydroExtremeIndex(x, ep, Mode = ms(k)), ...
        'shLowLevel:options:unknownName');
end
verifyNotEqual(testCase, Z{1}, Z{3});
verifyError(testCase, @() shLowLevel.hydroExtremeIndex(x, ep, Method = "SPI"), ...
    'shLowLevel:options:notAllowed');
end

function testWP28LeakageDataDrivenMethodIsVariant(testCase)
%TESTWP28LEAKAGEDATADRIVENMETHODISVARIANT A-016: leakageDataDriven's Variant
%   selects the variant; the deprecated Method was removed in 11.0.0 and is
%   refused by MATLAB.
lat = linspace(-89, 89, 17);
lon = (0:17) * (360/18);
[LO, LA] = meshgrid(lon, lat);
mask = double(cosd(LA) .* cosd(LO - 40) >= cosd(30));
T = 12;
t = (0:T-1)' / 12;
g = zeros(numel(lat), numel(lon), T);
for k = 1:T
    g(:, :, k) = (0.1 * sin(2*pi*t(k)) + 0.02 * t(k)) * mask + ...
        0.03 * cos(2*pi*t(k) + 1) * (1 - mask) .* cosd(LA);
end
for v = ["deviation", "scale"]
    [~, in] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = mask, Variant = v);
    verifyEqual(testCase, in.method, v);
    verifyError(testCase, @() shLowLevel.leakageDataDriven(g, lat, lon, ...
        Mask = mask, Method = v), 'shLowLevel:options:unknownName');
end
end

function testWP28DownloadDataPauseRetriesRenamed(testCase)
%TESTWP28DOWNLOADDATAPAUSERETRIESRENAMED A-019: downloadData takes PauseSec
%   and RateLimitRetries (the offline ICGEM lane, a local archive, fetches
%   with them); since 11.0.0 Pause (a prefix of PauseSec) raises removedName
%   and Retries is refused by MATLAB.
src = fullfile(shLowLevel.testDataDir(), 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmdir(mir, 's')); %#ok<NASGU>
nm = "ITSG-Grace2018_n60_2008-04.gfc";
copyfile(src, fullfile(mir, nm));
zf = fullfile(mir, 'series.zip');
zip(zf, fullfile(mir, char(nm)));
row = table(1, "01_TEST", "TC", "Series R", "01_TEST/TC/Series R", ...
    "file://" + string(mir), string(zf), 'VariableNames', ...
    {'idx', 'group', 'center', 'series', 'path', 'url', 'zip'});
FL = table(1, nm, string(fullfile(mir, nm)), ...
    'VariableNames', {'idx', 'name', 'url'});
base = {'Quiet', true, 'MaxTries', 1, 'FileList', FL};
dN = tempname; cN = onCleanup(@() rmdir(dN, 's')); %#ok<NASGU>
fN = shLowLevel.downloadData("icgem", row, base{:}, Dest = dN, ...
    PauseSec = 0, RateLimitRetries = 0);
verifyNotEmpty(testCase, fN);
dP = tempname;
verifyError(testCase, @() shLowLevel.downloadData("icgem", row, base{:}, ...
    Dest = dP, Pause = 0), 'shLowLevel:downloadData:removedName');
verifyError(testCase, @() shLowLevel.downloadData("icgem", row, base{:}, ...
    Dest = dP, Retries = 0), 'shLowLevel:options:unknownName');
verifyFalse(testCase, isfolder(dP), 'a refused call must not create Dest');
end

function testWP28SafeMovePauseIsBaseDelay(testCase)
%TESTWP28SAFEMOVEPAUSEISBASEDELAY A-019: safeMove takes BaseDelay; the
%   deprecated Pause was removed in 11.0.0 and is refused by MATLAB before
%   anything moves.
d = tempname; mkdir(d);
c = onCleanup(@() rmdir(d, 's')); %#ok<NASGU>
a = fullfile(d, 'a.bin'); b = fullfile(d, 'b.bin');
writematrix(1, a, 'FileType', 'text');
verifyError(testCase, @() shLowLevel.safeMove(a, b, Pause = 0.1), ...
    'shLowLevel:options:unknownName');
verifyTrue(testCase, isfile(a) && ~isfile(b));
shLowLevel.safeMove(a, b, BaseDelay = 0.1);
verifyTrue(testCase, isfile(b) && ~isfile(a));
end

function testWP28PlotSHSpectrumRefusesUnknownUnits(testCase)
%TESTWP28PLOTSHSPECTRUMREFUSESUNKNOWNUNITS A-034: Units other than mm or m
%   labelled metre values with the given unit; now refused. Any case of mm/m
%   still works as before.
fig = figure('Visible', 'off');
c = onCleanup(@() close(fig)); %#ok<NASGU>
n = (0:10)';
spec = struct('degree', n, 'degAmplitude', 1e-3 ./ (n + 1));
verifyError(testCase, @() shLowLevel.plotSHSpectrum(spec, ...
    Ax = axes('Parent', fig), Units = "cm"), 'shLowLevel:plotSHSpectrum:badUnits');
verifyError(testCase, @() shLowLevel.plotSHSpectrum(spec, ...
    Ax = axes('Parent', fig), Units = 3), 'shLowLevel:options:badType');
for u = {'mm', 'm', "MM", 'M'}
    ax = axes('Parent', fig);
    shLowLevel.plotSHSpectrum(spec, Ax = ax, Units = u{1});
    y = get(findobj(ax, 'Type', 'line'), 'YData');
    if iscell(y), y = y{1}; end
    verifyEqual(testCase, y(:), spec.degAmplitude(2:end) * 1000^strcmpi(u{1}, 'mm'));
end
end

function testWP28TaylorDiagramAx(testCase)
%TESTWP28TAYLORDIAGRAMAX D-005: taylorDiagram draws into Ax when given and
%   leaves the current axes alone; without Ax it uses gca as before.
fig = figure('Visible', 'off');
c = onCleanup(@() close(fig)); %#ok<NASGU>
cur = axes('Parent', fig);
other = axes('Parent', fig);
axes(cur);
h = shLowLevel.taylorDiagram(1, [0.8 1.1], [0.9 0.7], Ax = other);
verifyEqual(testCase, h, other);
verifyEmpty(testCase, findobj(cur, 'Type', 'line'));
verifyNotEmpty(testCase, findobj(other, 'Type', 'line'));
h0 = shLowLevel.taylorDiagram(1, 0.8, 0.9);
verifyEqual(testCase, h0, cur);
end

function testWP28ShCoefficientsDeclaredPassThrough(testCase)
%TESTWP28SHCOEFFICIENTSDECLAREDPASSTHROUGH D-008: compare/spectrum/triangle
%   declare the lane options and forward only those given: the results equal
%   the lane called directly, and an option the lane does not take is
%   refused at the method.
rng(7);
C = tril(randn(11)) * 1e-9; S = tril(randn(11), -1) * 1e-9; S(:, 1) = 0;
C(1, 1) = 1;
g = shCoefficients(C, S);
g2 = shCoefficients(C * 1.01, S);
lat = -80:20:80; lon = 0:30:330;
[r1, h1] = g.compare(g2, LatDeg = lat, LonDeg = lon, Names = ["a", "b"]);
[r2, h2] = shLowLevel.compareSolutions(g, g2, LatDeg = lat, LonDeg = lon, ...
    Names = ["a", "b"]);
verifyEqual(testCase, r1, r2);
verifyEqual(testCase, h1, h2);
verifyEqual(testCase, g.compare(g2), shLowLevel.compareSolutions(g, g2));
fig = figure('Visible', 'off');
c = onCleanup(@() close(fig)); %#ok<NASGU>
ax = axes('Parent', fig);
hs = g.spectrum(Ax = ax, Units = "m");
verifyEqual(testCase, ancestor(hs(1), 'axes'), ax);
ax2 = axes('Parent', fig);
verifyTrue(testCase, isgraphics(g.triangle(Ax = ax2, Nmax = 5)));
verifyError(testCase, @() g.spectrum(Ax = ax, Colour = "r"), ...
    'shLowLevel:options:unknownName');
end

function testWP28SeriesMatchToleranceDeprecated(testCase)
%TESTWP28SERIESMATCHTOLERANCEDEPRECATED compareSeries and shSeries.compare
%   take Tolerance (default 0.02 yr); the deprecated MatchTolerance was
%   removed in 11.0.0 and is refused by MATLAB in both.
tsA = wp28SeriesFixture(4, 24, 281);
tsB = wp28SeriesFixture(4, 24, 282);
idx = shLowLevel.shIndex(4);
b = ones(idx.P, 1);
rNew = shLowLevel.compareSeries({tsA, tsB}, Basin = b, Idx = idx, Tolerance = 0.03);
verifyError(testCase, @() shLowLevel.compareSeries({tsA, tsB}, ...
    Basin = b, Idx = idx, MatchTolerance = 0.03), 'shLowLevel:options:unknownName');
rDef = shLowLevel.compareSeries({tsA, tsB}, Basin = b, Idx = idx);
rDef2 = shLowLevel.compareSeries({tsA, tsB}, Basin = b, Idx = idx, Tolerance = 0.02);
verifyEqual(testCase, rDef, rDef2, 'the default Tolerance is 0.02 yr');
cNew = tsA.compare(tsB, Basin = b, Idx = idx, Tolerance = 0.03);
verifyEqual(testCase, cNew, rNew, 'ts.compare is not the lane');
verifyError(testCase, @() tsA.compare(tsB, Basin = b, Idx = idx, ...
    MatchTolerance = 0.03), 'shLowLevel:options:unknownName');
end

function testWP28SeriesCompareDeclaredOptions(testCase)
%TESTWP28SERIESCOMPAREDECLAREDOPTIONS D-008: ts.compare declares the lane's
%   options (no varargin) and forwards only those given; an unknown option
%   is refused by the method itself.
tsA = wp28SeriesFixture(4, 24, 283);
tsB = wp28SeriesFixture(4, 24, 284);
idx = shLowLevel.shIndex(4);
b = (1:idx.P)';
c1 = tsA.compare({tsB}, Basin = b, Idx = idx, Names = ["a", "b"]);
c2 = shLowLevel.compareSeries({tsA, tsB}, Basin = b, Idx = idx, Names = ["a", "b"]);
verifyEqual(testCase, c1, c2);
verifyError(testCase, @() tsA.compare(tsB, Bogus = 1), ...
    ?MException);
end

function testWP28SeriesSecondSigmaDeprecated(testCase)
%TESTWP28SERIESSECONDSIGMADEPRECATED kalmanChain and shSeries.kalman take
%   SecondSigma; the deprecated SecondNoise was removed in 11.0.0 and is
%   refused by MATLAB in both.
tsObs = wp28SeriesFixture(3, 36, 285);
tsSec = wp28SeriesFixture(3, 36, 286);
tsModel = wp28SeriesFixture(3, 60, 287);
sig = 1e-11 * ones(4, 1);
args = {'ModelSeries', tsModel, 'SecondSeries', tsSec, 'MinOverlap', 12, ...
    'SecondTolerance', 0.02};
[aN, rN] = shLowLevel.kalmanChain(tsObs, args{:}, SecondSigma = sig);
verifyEqual(testCase, rN.second.sigma, [0; 0; 1e-11; 1e-11]);
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, args{:}, ...
    SecondNoise = sig), 'shLowLevel:options:unknownName');
[bN, iN] = tsObs.kalman(args{:}, SecondSigma = sig);
verifyEqual(testCase, bN, aN);
verifyEqual(testCase, iN, rN);
verifyError(testCase, @() tsObs.kalman(args{:}, SecondNoise = sig), ...
    'shLowLevel:options:unknownName');
verifyError(testCase, @() shLowLevel.kalmanChain(tsObs, args{:}, ...
    SecondSigma = [1 2 3]), 'shLowLevel:kalmanChain:badSecondNoise');
end

function testWP28SeriesCombineCentersSigma2(testCase)
%TESTWP28SERIESCOMBINECENTERSSIGMA2 A-020: combineCenters' info carries
%   sigma2 and w; the deprecated s2 and weights were removed in 11.0.0.
tc = cell(1, 3);
for c = 1:3
    tc{c} = wp28SeriesFixture(4, 12, 290 + c);
end
[~, info] = shLowLevel.combineCenters(tc, MaxIter = 2);
verifyTrue(testCase, all(isfield(info, ["sigma2", "w"])));
verifyFalse(testCase, any(isfield(info, ["s2", "weights"])));
end

function testWP28SeriesClimatologyEvalAt(testCase)
%TESTWP28SERIESCLIMATOLOGYEVALAT A-027: shClimatology.evalAt evaluates the
%   model; the deprecated eval was removed in 11.0.0.
clim = wp28SeriesFixture(4, 24, 295).climatology(Periods = 0.5 / 1.1);
g1 = clim.evalAt(2006.37);
verifyClass(testCase, g1, 'shCoefficients');
verifyEqual(testCase, g1.epoch, 2006.37);
verifyFalse(testCase, ismethod(clim, 'eval'));
verifyError(testCase, @() clim.eval(2006.37), 'MATLAB:noSuchMethodOrField');
end

function testWP28SeriesTrendBreaksFC(testCase)
%TESTWP28SERIESTRENDBREAKSFC A-028: trendBreaks returns FC and pValueC; the
%   deprecated F and pValue were removed in 11.0.0.
out = wp28SeriesFixture(3, 36, 296).trendBreaks(Breaks = 2006.5);
verifyTrue(testCase, all(isfield(out, ["FC", "pValueC"])));
verifyFalse(testCase, any(isfield(out, ["F", "pValue"])));
end

function testWP28SeriesConstructorSizes(testCase)
%TESTWP28SERIESCONSTRUCTORSIZES D-010: the raw-stack constructor refuses
%   sigma stacks and Names of another size, which it attached to the wrong
%   epochs before.
n1 = 4; T = 5;
C = randn(n1, n1, T); S = randn(n1, n1, T);
ep = 2000 + (T:-1:1)';                         % reversed: the sort permutes
sg = ones(n1, n1, T);
verifyError(testCase, @() shSeries(C, Ss = S, Epochs = ep, ...
    SigmaCs = sg(:, :, 1:T-1), SigmaSs = sg(:, :, 1:T-1)), ...
    'shSeries:shSeries:badSigma');
verifyError(testCase, @() shSeries(C, Ss = S, Epochs = ep, SigmaCs = sg), ...
    'shSeries:shSeries:badSigma');
verifyError(testCase, @() shSeries(C, Ss = S, Epochs = ep, SigmaSs = sg), ...
    'shSeries:shSeries:badSigma');
verifyError(testCase, @() shSeries(C, Ss = S, Epochs = ep, ...
    SigmaCs = ones(n1 + 1, n1 + 1, T), SigmaSs = ones(n1 + 1, n1 + 1, T)), ...
    'shSeries:shSeries:badSigma');
verifyError(testCase, @() shSeries(C, Ss = S, Epochs = ep, ...
    Names = ["a"; "b"]), 'shSeries:shSeries:badNames');
ts = shSeries(C, Ss = S, Epochs = ep, SigmaCs = sg, SigmaSs = 2 * sg, ...
    Names = "n" + string((1:T)'));
verifyEqual(testCase, ts.names, "n" + string((T:-1:1)'));
verifyEqual(testCase, ts.sigmaSs, 2 * sg);
end

function testWP28SeriesForwardedOptions(testCase)
%TESTWP28SERIESFORWARDEDOPTIONS D-011: ts.climatology forwards HuberK and
%   MaxIter, ts.leakageDataDriven forwards Algorithm, each only when given.
ts = wp28SeriesFixture(4, 24, 297);
[c0, r0] = ts.climatology(Robust = true);
[c1, r1] = ts.climatology(Robust = true, HuberK = 1.5, MaxIter = 10);
verifyEqual(testCase, c1, c0, 'HuberK/MaxIter at the lane defaults change the fit');
verifyEqual(testCase, r1, r0);
n1 = ts.nmax + 1;
X = [reshape(ts.Cs, n1^2, ts.nEpochs); reshape(ts.Ss, n1^2, ts.nEpochs)];
[~, ~, coef] = shLowLevel.fitDeterministicModel(X, ts.epochs, Robust = true, ...
    T0 = mean(ts.epochs), HuberK = 1.0, MaxIter = 3);
c2 = ts.climatology(Robust = true, HuberK = 1.0, MaxIter = 3);
verifyEqual(testCase, c2.trendC, reshape(coef(2, 1:n1^2), n1, n1), ...
    'HuberK/MaxIter are not forwarded');
verifyNotEqual(testCase, c2.trendC, c0.trendC, 'HuberK = 1 should change the robust fit');
lat = linspace(-80, 80, 17);
lon = (0:23) * 15;
[LO, LA] = meshgrid(lon, lat);
mask = double(cosd(LA) .* cosd(LO - 40) >= cosd(30));
kn = [0; 0.021; -0.3054; -0.1960; -0.1336];
[f1, i1] = ts.leakageDataDriven(lat, lon, Mask = mask, Filter = "gauss500", ...
    kn = kn, Algorithm = "chain");
stack = zeros(numel(lat), numel(lon), ts.nEpochs);
for k = 1:ts.nEpochs
    stack(:, :, k) = ts.at(k).synthesis(lat, lon, Quantity = "ewh", kn = kn);
end
[f2, i2] = shLowLevel.leakageDataDriven(stack, lat, lon, Mask = mask, ...
    Filter = "gauss500", Algorithm = "chain", GM = ts.GM, R = ts.R);
verifyEqual(testCase, f1, f2);
verifyEqual(testCase, i1, i2);
verifyEqual(testCase, string(i1.algorithm), "chain");
[~, i3] = ts.leakageDataDriven(lat, lon, Mask = mask, Filter = "gauss500", ...
    kn = kn, Algorithm = "operator");
verifyEqual(testCase, string(i3.algorithm), "operator", 'Algorithm is not forwarded');
end

function testWP28SeriesLeakageDataDrivenVariant(testCase)
%TESTWP28SERIESLEAKAGEDATADRIVENVARIANT A-016: ts.leakageDataDriven
%   declares Variant and forwards it; the deprecated Method was removed in
%   11.0.0 and is refused by MATLAB at the method.
ts = wp28SeriesFixture(4, 24, 298);
lat = linspace(-80, 80, 17);
lon = (0:23) * 15;
[LO, LA] = meshgrid(lon, lat);
mask = double(cosd(LA) .* cosd(LO - 40) >= cosd(30));
kn = [0; 0.021; -0.3054; -0.1960; -0.1336];
a = {'Mask', mask, 'Filter', "gauss500", 'kn', kn};
for v = ["deviation", "scale"]
    [~, iN] = ts.leakageDataDriven(lat, lon, a{:}, Variant = v);
    verifyEqual(testCase, iN.method, v);
    verifyError(testCase, @() ts.leakageDataDriven(lat, lon, a{:}, Method = v), ...
        'shLowLevel:options:unknownName');
end
end

function testWP28ShippedGravisFolder(testCase)
%TESTWP28SHIPPEDGRAVISFOLDER A-018: shippedGravisFolder returns the shipped
%   data/gravis folder; the old name gravisDataFolder was removed in 11.0.0.
p = shLowLevel.shippedGravisFolder();
verifyClass(testCase, p, 'string');
verifyTrue(testCase, isscalar(p) && isfolder(p));
verifyTrue(testCase, endsWith(p, fullfile('data', 'gravis')));
verifyTrue(testCase, isfile(fullfile(p, "basins_rivbas.json")));
verifyEmpty(testCase, which('shLowLevel.gravisDataFolder'));
verifyError(testCase, @() shLowLevel.gravisDataFolder(), ...
    'MATLAB:undefinedVarOrClass');
end

function testWP28GravisFolderOption(testCase)
%TESTWP28GRAVISFOLDEROPTION D-001: GravisFolder= is the positional
%   GRAVISFOLDER by name in gravisL2B and twsChain: the option, the
%   positional argument and (for the shipped folder) neither give
%   identical results. Synthetic GSM-2 months
%   of 2005 (the shipped GravIS tables cover them).
d = tempname; mkdir(d); c = onCleanup(@() rmdir(d, 's'));
n1 = 7;
rng(2801);
lowS = tril(ones(n1), -1); lowS(:, 1) = 0;
first = [1 32 60 91 121 152]; last = [31 59 90 120 151 181];
for k = 1:numel(first)
    C = 1e-10 * tril(randn(n1)); C(1, 1) = 1;
    g = shCoefficients(C, 1e-10 * lowS .* randn(n1));
    g.write(fullfile(d, sprintf("GSM-2_2005%03d-2005%03d_TEST.gfc", ...
        first(k), last(k))), Sidecar = false);
end
gf = shLowLevel.shippedGravisFolder();
% gravisL2B
[tsP, repP] = shLowLevel.gravisL2B(d, gf, Quiet = true);
[tsO, repO] = shLowLevel.gravisL2B(d, GravisFolder = gf, Quiet = true);
[tsN, repN] = shLowLevel.gravisL2B(d, Quiet = true);
for r = {repO, repN}
    verifyEqual(testCase, rmfield(r{1}, 'created'), rmfield(repP, 'created'));
end
for t = {tsO, tsN}
    verifyEqual(testCase, t{1}.Cs, tsP.Cs);
    verifyEqual(testCase, t{1}.Ss, tsP.Ss);
    verifyEqual(testCase, t{1}.epochs, tsP.epochs);
end
% twsChain
a = {'kn', zeros(n1, 1), 'Filter', "none", 'Basins', "Elbe River", ...
    'GridStep', 5, 'GIAFile', "", 'Quiet', true};
outP = shLowLevel.twsChain(d, gf, a{:});
outO = shLowLevel.twsChain(d, a{:}, GravisFolder = gf);
verifyEqual(testCase, outO, outP);
end

function testWP28GravisFolderOptionIceChains(testCase)
%TESTWP28GRAVISFOLDEROPTIONICECHAINS D-001: greenlandChain and
%   antarcticaChain give identical results for GravisFolder= and the
%   positional GRAVISFOLDER, on a precomputed trend grid (the folder
%   resolves the basin file).
gf = shLowLevel.shippedGravisFolder();
lat = (-89:2:89)'; lon = (1:2:359)';
[LO, LA] = meshgrid(lon, lat);
tg = 0.01 * exp(-((LA - 72).^2 + (LO - 318).^2 / 4) / 30);
S = struct('trendGrid', tg, 'lat', lat, 'lon', lon, 'sigTrend', NaN);
ws = warning('off', 'shLowLevel:leakageCorrect:unregularised');
c0 = onCleanup(@() warning(ws));
b = {'kn', zeros(200, 1), 'TrendGrid', S, 'Filter', "none", ...
    'NoiseLevel', 1e-6, 'MaxIter', 3, 'NeighbourBoxes', [], 'Quiet', true};
for f = {@shLowLevel.greenlandChain, @shLowLevel.antarcticaChain}
    [gP, rP] = f{1}("", gf, b{:});
    [gO, rO] = f{1}("", b{:}, GravisFolder = gf);
    verifyEqual(testCase, gO, gP);
    verifyEqual(testCase, rmfield(rO, 'created'), rmfield(rP, 'created'));
end
end

function testWP28TwoGravisFolders(testCase)
%TESTWP28TWOGRAVISFOLDERS D-001: a GRAVISFOLDER and a different
%   GravisFolder= are refused with <function>:twoGravisFolders before any
%   data is read.
nf = tempname;
verifyError(testCase, @() shLowLevel.gravisL2B(nf, "a", GravisFolder = "b"), ...
    'shLowLevel:gravisL2B:twoGravisFolders');
verifyError(testCase, @() shLowLevel.twsChain(nf, "a", kn = zeros(7, 1), ...
    GravisFolder = "b"), 'shLowLevel:twsChain:twoGravisFolders');
verifyError(testCase, @() shLowLevel.greenlandChain(nf, "a", ...
    GravisFolder = "b"), 'shLowLevel:greenlandChain:twoGravisFolders');
verifyError(testCase, @() shLowLevel.antarcticaChain(nf, "a", ...
    GravisFolder = "b"), 'shLowLevel:antarcticaChain:twoGravisFolders');
end

function testWP28ObpOceanNoKn(testCase)
%TESTWP28OBPOCEANNOKN A-031: obpChain and oceanChain raise noKn, as the
%   sibling chains do (missingKn before 10.6.0).
verifyError(testCase, @() shLowLevel.obpChain(tempdir), ...
    'shLowLevel:obpChain:noKn');
verifyError(testCase, @() shLowLevel.oceanChain(tempdir), ...
    'shLowLevel:oceanChain:noKn');
end

function testWP28ObpOceanGMR(testCase)
%TESTWP28OBPOCEANGMR D-004: obpChain and oceanChain take GM and R; the
%   defaults are the former literals (an explicit pass of them is
%   identical), and R reaches the pixel areas (oceanArea scales by the
%   square of R exactly).
d = tempname; mkdir(d); c1 = onCleanup(@() rmdir(d, 's'));
gadD = tempname; mkdir(gadD); c2 = onCleanup(@() rmdir(gadD, 's'));
nmax = 6; n1 = nmax + 1;
mn = shLowLevel.readSHM(fullfile(shLowLevel.shippedGravisFolder(), ...
    "GRAVIS-2B_COSTG_0200_MEAN_2002095-2020091_NFIL_0001.gz"), Nmax = nmax);
first = [1 32 60 91 121 152 182 213]; last = [31 59 90 120 151 181 212 243];
rng(2802);
lowS = tril(ones(n1), -1); lowS(:, 1) = 0;
gD = shCoefficients(1e-10 * tril(randn(n1)), 1e-10 * lowS .* randn(n1));
for k = 1:numel(first)
    g = shCoefficients(mn.C + 1e-10 * k * tril(randn(n1)), ...
        mn.S + 1e-10 * lowS .* randn(n1));
    nm = sprintf("2005%03d-2005%03d_TEST.gfc", first(k), last(k));
    g.write(fullfile(d, "GSM-2_" + nm), Sidecar = false);
    gD.write(fullfile(gadD, "GAD-2_" + nm), Sidecar = false);
end
GM0 = 3.986004415e14; R0 = 6378136.3;
a = {'kn', zeros(n1, 1), 'OceanMask', @(la, lo) la < 0, 'GridStep', 10, ...
    'CoastBufferKm', 0, 'Filter', "none", 'Quiet', true};
[o0, r0] = shLowLevel.oceanChain(d, a{:});
[o1, r1] = shLowLevel.oceanChain(d, a{:}, GM = GM0, R = R0);
verifyEqual(testCase, o1, o0);
verifyEqual(testCase, r1, r0);
o2 = shLowLevel.oceanChain(d, a{:}, R = 2 * R0);
verifyEqual(testCase, o2.oceanArea, 4 * o0.oceanArea, RelTol = 1e-15);
b = {'kn', zeros(n1, 1), 'OceanMask', @(la, lo) la < 0, 'GridStep', 10, ...
    'GADFolder', gadD, 'Quiet', true};
[p0, q0] = shLowLevel.obpChain(d, b{:});
[p1, q1] = shLowLevel.obpChain(d, b{:}, GM = GM0, R = R0);
verifyEqual(testCase, p1, p0);
verifyEqual(testCase, q1, q0);
p2 = shLowLevel.obpChain(d, b{:}, R = 2 * R0);
verifyNotEqual(testCase, p2.grid, p0.grid);
end

function testWP28LegendreALFRejectsDegreeLatitude(testCase)
% D-013: a latitude in degrees gave plausible numbers; it now fails the
% arguments block. Radians, the poles, a single latitude and a
% complex-step argument (derivative probes) still pass.
verifyError(testCase, @() shLowLevel.legendreALF(10, deg2rad(45) * 180 / pi), ...
    'MATLAB:validators:mustBeInRange');
verifyError(testCase, @() shLowLevel.legendreALF(10, NaN), ...
    'MATLAB:validators:mustBeInRange');
verifyError(testCase, @() shLowLevel.legendreALF(-1, 0.3), ...
    'MATLAB:validators:mustBeNonnegative');
verifyError(testCase, @() shLowLevel.legendreALF(2.5, 0.3), ...
    'MATLAB:validators:mustBeInteger');
P = shLowLevel.legendreALF(4, [-pi/2, 0, pi/2]);
verifySize(testCase, P, [5 5 3]);
verifyClass(testCase, shLowLevel.legendreALF(4, single(0.3)), 'double');
Pc = shLowLevel.legendreALF(4, 0.3 + 1i*1e-30);
verifyEqual(testCase, real(Pc), shLowLevel.legendreALF(4, 0.3));
verifyEqual(testCase, shLowLevel.legendreALF(3, zeros(1, 0)), zeros(4, 4, 0));
end

function testWP28ShEvalGFCTAndCrossoverArguments(testCase)
% D-013: shEvalGFCT and shSpectralCrossover validate their inputs.
model = struct('C', zeros(3), 'S', zeros(3), 'variableTerms', ...
    struct('type', 'trnd', 'n', 2, 'm', 0, 'C', 1e-11, 'S', 0, ...
    't0', 2005, 't1', NaN, 'period', NaN));
[Ct, ~] = shLowLevel.shEvalGFCT(model, 2006);
verifyEqual(testCase, Ct(3, 1), 1e-11);
verifyError(testCase, @() shLowLevel.shEvalGFCT(model, [2006 2007]), ...
    'MATLAB:validation:IncompatibleSize');
verifyError(testCase, @() shLowLevel.shEvalGFCT({model}, 2006), ...
    'MATLAB:validation:UnableToConvert');
spec = struct('degree', (0:3)', 'degAmplitude', [1; 1; 1; 1], ...
    'errAmplitude', [0.1; 0.5; 2; 3]);
verifyEqual(testCase, shLowLevel.shSpectralCrossover(spec), 2);
verifyError(testCase, @() shLowLevel.shSpectralCrossover([spec, spec]), ...
    'MATLAB:validation:IncompatibleSize');
end

function testWP28MissingLoveNumbersRaisesDocumentedId(testCase)
% D-014: omitting a REQUIRED Love-number option raised MATLAB's
% "Unrecognized field"; it now raises the documented missingLoveNumbers.
L = 4;
C = zeros(L+1); S = zeros(L+1); C(3, 1) = 1e-10;
k = -0.3 * ones(L+1, 1); h = -0.6 * ones(L+1, 1); l = 0.02 * ones(L+1, 1);
lat = [-30 0 30]; lon = [0 90 180];
id = 'shLowLevel:shSynthesisDeformation:missingLoveNumbers';
verifyError(testCase, @() shLowLevel.shSynthesisDeformation(C, S, 6.4e6, lat, lon, ...
    hn = h, ln = l), id);
verifyError(testCase, @() shLowLevel.shSynthesisDeformation(C, S, 6.4e6, lat, lon, ...
    kn = k, ln = l), id);
verifyError(testCase, @() shLowLevel.shSynthesisDeformation(C, S, 6.4e6, lat, lon, ...
    kn = k, hn = h), id);
up = shLowLevel.shSynthesisDeformation(C, S, 6.4e6, lat, lon, kn = k, hn = h, ln = l);
verifySize(testCase, up, [3 3]);
idx = shLowLevel.shIndex(L, Nmin = 0);
ocean = true(10, 1);
id = 'shLowLevel:seaLevelFingerprint:missingLoveNumbers';
verifyError(testCase, @() shLowLevel.seaLevelFingerprint(ocean, ocean, idx, hn = h), id);
verifyError(testCase, @() shLowLevel.seaLevelFingerprint(ocean, ocean, idx, kn = k), id);
end

function testWP28AssertIdentifiers(testCase)
% D-017: the asserts without an identifier now raise documented ids,
% with the message text unchanged.
idx = shLowLevel.shIndex(3, Nmin = 2);
P = idx.P;
X = randn(P, 6);
verifyError(testCase, @() shLowLevel.buildNoiseCov(X, idx, Mode = 'full', ...
    FullCov = eye(P + 1)), 'shLowLevel:buildNoiseCov:badFullCov');
verifyError(testCase, @() shLowLevel.buildNoiseCov(X, idx, Mode = 'full'), ...
    'shLowLevel:buildNoiseCov:badFullCov');
verifyError(testCase, @() shLowLevel.buildNoiseCov(X(2:end, :), idx), ...
    'shLowLevel:buildNoiseCov:sizeMismatch');
verifyError(testCase, @() shLowLevel.buildSignalCov(X(2:end, :), eye(P), idx), ...
    'shLowLevel:buildSignalCov:sizeMismatch');
verifyError(testCase, @() shLowLevel.vceRescale(eye(P), X, idx, Nmin = 4), ...
    'shLowLevel:vceRescale:noRows');
t = 2005 + (0:11)' / 12;
verifyError(testCase, @() shLowLevel.fitDeterministicModel(randn(P, 11), t), ...
    'shLowLevel:fitDeterministicModel:sizeMismatch');
verifyError(testCase, @() shLowLevel.fitDeterministicModel(randn(P, 12), t, ...
    Weights = ones(11, 1)), 'shLowLevel:fitDeterministicModel:badWeights');
verifyError(testCase, @() shLowLevel.fitDeterministicModel(randn(P, 12), t, ...
    Weights = [-1; ones(11, 1)]), 'shLowLevel:fitDeterministicModel:badWeights');
try
    shLowLevel.fitDeterministicModel(randn(P, 12), t, Weights = ones(11, 1));
catch err
    verifyEqual(testCase, err.message, 'Weights must be T x 1, nonnegative.');
end
end

function testWP28FetchICGEMEmptyDownloadId(testCase)
% D-017: the private ICGEM lane's empty-download assert raises
% shLowLevel:downloadData:badFile (a local url is copied, the lane's
% testing path).
src = [tempname, '.dat'];
fid = fopen(src, 'w'); fclose(fid);
dest = tempname;
c = onCleanup(@() wp28CleanUp(src, dest)); %#ok<NASGU>
row = table("m", string(src), 'VariableNames', {'name', 'url'});
verifyError(testCase, @() shLowLevel.downloadData("icgem", row, ...
    Dest = string(dest), Quiet = true), 'shLowLevel:downloadData:badFile');
end

function testWP28NmaxNaNMeansNoTruncation(testCase)
% D-018: readDDK and readLoveNumbers accept Nmax [] or NaN as "no
% truncation", like the other readers' NaN.
W = struct('nmax', 3, 'blocks', struct('m', 0, 'cs', 0, 'n', (0:3)', ...
    'M', magic(4)), 'name', "t");
verifyEqual(testCase, shLowLevel.readDDK(W, Nmax = NaN), shLowLevel.readDDK(W));
verifyEqual(testCase, shLowLevel.readDDK(W, Nmax = []), shLowLevel.readDDK(W));
W2 = shLowLevel.readDDK(W, Nmax = 2);
verifyEqual(testCase, W2.nmax, 2);
verifyError(testCase, @() shLowLevel.readDDK(W, Nmax = 2.5), ...
    'shLowLevel:options:badValue');
verifyError(testCase, @() shLowLevel.readDDK(W, Nmax = -1), ...
    'shLowLevel:options:badValue');
f = [tempname, '.txt'];
fid = fopen(f, 'w');
fprintf(fid, '%d %.4f %.4f %.4f\n', [(0:5); -0.3 * (0:5); -0.5 * (0:5); 0.1 * (0:5)]);
fclose(fid);
c = onCleanup(@() delete(f)); %#ok<NASGU>
L0 = shLowLevel.readLoveNumbers(f, Columns = "n k h l");
verifyEqual(testCase, shLowLevel.readLoveNumbers(f, Columns = "n k h l", Nmax = NaN), L0);
L3 = shLowLevel.readLoveNumbers(f, Columns = "n k h l", Nmax = 3);
verifyEqual(testCase, numel(L3.kn), 4);
end

function testWP28DemoUnknownCaseBeforeAnyRuns(testCase)
% D-020: an unknown id is rejected before the first case runs (before
% 10.6.0, D01 ran first and printed its banner).
log = [tempname, '.txt'];
c = onCleanup(@() wp28DeleteIfFile(log)); %#ok<NASGU>
diary(log);
try
    demo_shAnalysis(["D01", "noSuchCase"], Visible = false);
    id = ''; msg = '';
catch err
    id = err.identifier; msg = err.message;
end
diary off
verifyEqual(testCase, id, 'shAnalysis:demo:unknownCase');
verifyEqual(testCase, msg, 'Unknown case noSuchCase (try "list").');
verifyFalse(testCase, contains(fileread(log), '=== D01'));
end

function ts = wp28SeriesFixture(nmax, T, seed)
%WP28SERIESFIXTURE Deterministic raw-stack series: coefficients falling as
%   1/(n+1)^2, a trend and an annual term, formal sigmas, monthly epochs.
rng(seed);
n1 = nmax + 1;
dec = 1 ./ ((0:nmax)' + 1) .^ 2;
ep = 2005 + ((1:T)' - 0.5) / 12;
A = tril(randn(n1) .* dec) * 1e-9;
Cs = zeros(n1, n1, T);
Ss = zeros(n1, n1, T);
for k = 1:T
    dt = ep(k) - 2006;
    Cs(:, :, k) = tril(randn(n1) .* dec) * 1e-10 + A * (0.3 * dt + ...
        cos(2 * pi * dt));
    s = tril(randn(n1) .* dec) * 1e-10 + A * sin(2 * pi * dt);
    s(:, 1) = 0;
    Ss(:, :, k) = s;
end
sig = repmat(tril(1e-11 * ones(n1)), 1, 1, T);
ts = shSeries(Cs, Ss = Ss, Epochs = ep, SigmaCs = sig, SigmaSs = sig);
end

function wp28DeleteIfFile(f)
%WP28DELETEIFFILE Stop the diary and delete its file if it exists.
diary off
if isfile(f), delete(f); end
end

function wp28CleanUp(src, dest)
%WP28CLEANUP Delete a temporary source file and destination folder.
if isfile(src), delete(src); end
if isfolder(dest), rmdir(dest, 's'); end
end

% ------------------------------------------------ 10.7.0: C-018 one N/b reader, C-019 one fetch-verify-swap

function testU107C018SinexFormWinsOverNb(testCase)
% A readSINEX NEQ with a non-empty M wins over N/b in all three functions
% (neqCombine used to prefer N/b).
[idx, Nnb, bnb, Ns, xs] = u107NeqFixture();
sx = struct('M', Ns, 'x', xs, 'kind', 'NEQ', 'stats', struct('wsos', 9, 'nobs', 90));
both = sx; both.N = Nnb; both.b = bnb; both.ltpl = 1; both.nobs = 2;
xb = shLowLevel.neqCombine(both, Weights = 1);
verifyTrue(testCase, isequal(xb, shLowLevel.neqCombine(sx, Weights = 1)));
verifyFalse(testCase, isequal(xb, shLowLevel.neqCombine( ...
    struct('N', Nnb, 'b', bnb), Weights = 1)));
obs = struct('n', 2, 'm', 0, 'cs', 0, 'value', 1e-3, 'sigma', 1e-2);
verifyTrue(testCase, isequal(shLowLevel.neqAddCoefficients(both, idx, obs), ...
    shLowLevel.neqAddCoefficients(sx, idx, obs)));
B = shLowLevel.regionalBasis(idx, [], Type = "sh");
rb = shLowLevel.regionalNEQ(B, "neq", NEQ = both);
verifyTrue(testCase, isequal(rb, shLowLevel.regionalNEQ(B, "neq", NEQ = sx)));
verifyEqual(testCase, [rb.ltpl, rb.nobs], [9, 90]);
end

function testU107C018StatisticsAreReadEachOnItsOwn(testCase)
% wsos and nobs are each read on their own, NaN when absent or empty
% (neqAddCoefficients used to need both; an empty wsos broke neqCombine).
[idx, ~, ~, Ns, xs] = u107NeqFixture();
sx = @(st) struct('M', Ns, 'x', xs, 'kind', 'NEQ', 'stats', st);
obs = struct('n', 2, 'm', 0, 'cs', 0, 'value', 1e-3, 'sigma', 1e-2);
q = shLowLevel.neqAddCoefficients(sx(struct('wsos', 9)), idx, obs);
verifyEqual(testCase, q.ltpl, 9 + (1 / 1e-2 ^ 2) * 1e-3 ^ 2);  % the code's own expression
verifyFalse(testCase, isfield(q, 'nobs'));
q = shLowLevel.neqAddCoefficients(sx(struct('nobs', 90)), idx, obs);
verifyEqual(testCase, q.nobs, 91);
verifyFalse(testCase, isfield(q, 'ltpl'));
for bad = {[], NaN}
    q = shLowLevel.neqAddCoefficients(struct('N', Ns, 'b', Ns * xs, ...
        'ltpl', bad{1}, 'nobs', 90), idx, obs);
    verifyFalse(testCase, isfield(q, 'ltpl'));
    verifyEqual(testCase, q.nobs, 91);
end
B = shLowLevel.regionalBasis(idx, [], Type = "sh");
r = shLowLevel.regionalNEQ(B, "neq", NEQ = sx(struct('wsos', [], 'nobs', 7)));
verifyTrue(testCase, isnan(r.ltpl));
verifyEqual(testCase, r.nobs, 7);
e = sx(struct('wsos', [], 'nobs', 90));
verifyEqual(testCase, shLowLevel.neqCombine(e, Weights = 1), ...
    shLowLevel.neqCombine(sx(struct([])), Weights = 1));
verifyError(testCase, @() shLowLevel.neqCombine([e, e]), ...
    'shLowLevel:neqCombine:needStats');
end

function testU107C018EmptyNIsNoNormalEquation(testCase)
% Empty N and b are no normal equation: each function's own identifier.
[idx, Nnb] = u107NeqFixture();
e = struct('N', [], 'b', []);
verifyError(testCase, @() shLowLevel.neqCombine(e, Weights = 1), ...
    'shLowLevel:neqCombine:badInput');
verifyError(testCase, @() shLowLevel.neqCombine(struct('N', Nnb), Weights = 1), ...
    'shLowLevel:neqCombine:badInput');
obs = struct('n', 2, 'm', 0, 'cs', 0, 'value', 1e-3, 'sigma', 1e-2);
verifyError(testCase, @() shLowLevel.neqAddCoefficients(e, idx, obs), ...
    'shLowLevel:neqAddCoefficients:badNeq');
B = shLowLevel.regionalBasis(idx, [], Type = "sh");
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq", NEQ = e), ...
    'shLowLevel:regionalNEQ:missingInput');
end

function testU107C018CovarianceIsNeverANormalMatrix(testCase)
% An M without kind 'NEQ' (a COVA result) is never read as a normal matrix
% (regionalNEQ used to accept it); with N/b beside it, N/b is used.
[idx, Nnb, bnb, Ns, xs] = u107NeqFixture();
cova = struct('M', inv(Ns), 'x', xs, 'kind', 'COVA', ...
    'stats', struct('wsos', 9, 'nobs', 90));
obs = struct('n', 2, 'm', 0, 'cs', 0, 'value', 1e-3, 'sigma', 1e-2);
B = shLowLevel.regionalBasis(idx, [], Type = "sh");
verifyError(testCase, @() shLowLevel.neqCombine(cova, Weights = 1), ...
    'shLowLevel:neqCombine:notNEQ');
verifyError(testCase, @() shLowLevel.neqAddCoefficients(cova, idx, obs), ...
    'shLowLevel:neqAddCoefficients:badNeq');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq", NEQ = cova), ...
    'shLowLevel:regionalNEQ:missingInput');
verifyError(testCase, @() shLowLevel.regionalNEQ(B, "neq", ...
    NEQ = rmfield(cova, 'kind')), 'shLowLevel:regionalNEQ:missingInput');
nb = struct('N', Nnb, 'b', bnb);
withNb = cova; withNb.N = Nnb; withNb.b = bnb;
verifyTrue(testCase, isequal(shLowLevel.neqCombine(withNb, Weights = 1), ...
    shLowLevel.neqCombine(nb, Weights = 1)));
verifyTrue(testCase, isequal(shLowLevel.neqAddCoefficients(withNb, idx, obs), ...
    shLowLevel.neqAddCoefficients(nb, idx, obs)));
rc = shLowLevel.regionalNEQ(B, "neq", NEQ = withNb);
verifyTrue(testCase, isequal(rc.N, shLowLevel.regionalNEQ(B, "neq", NEQ = nb).N));
verifyTrue(testCase, isnan(rc.ltpl) && isnan(rc.nobs));
end

function [idx, Nnb, bnb, Ns, xs] = u107NeqFixture()
%U107NEQFIXTURE Two different positive definite normal equations on shIndex(3).
idx = shLowLevel.shIndex(3);
P = idx.P;
rng(7);
A = randn(P + 5, P); Nnb = A' * A + eye(P); Nnb = (Nnb + Nnb') / 2;
A = randn(P + 5, P); Ns = A' * A + eye(P); Ns = (Ns + Ns') / 2;
bnb = randn(P, 1);
xs = Ns \ randn(P, 1);
end

function testU107MirrorMissingWarnsInEveryLane(tc)
%TESTU107MIRRORMISSINGWARNSINEVERYLANE 10.7.0 (C-019): a file a local mirror
%   lacks warns shLowLevel:downloadData:mirrorMissing in every lane and is in
%   info.failed as "NAME (shLowLevel:downloadData:mirrorMissing): not in
%   mirror: PATH" ("itsg": in info.missing). Before, only "tn" warned
%   (tnFailed, Quiet = false) and "itsg" did not check the mirror at all.
mir = u107Folder(tc); dst = u107Folder(tc);
id = 'shLowLevel:downloadData:mirrorMissing';
nmD = shLowLevel.ddkNames();
[~, i1] = verifyWarning(tc, @() shLowLevel.downloadData("ddk", 2, Dest = dst, ...
    BaseURL = mir, Quiet = true), id);
verifyEqual(tc, i1.failed, nmD(2) + " (" + id + "): not in mirror: " ...
    + string(fullfile(mir, nmD(2))));
[~, i2] = verifyWarning(tc, @() shLowLevel.downloadData("tn", "CSR", TN14 = false, ...
    Dest = dst, BaseURL = mir, Quiet = true), id);
verifyTrue(tc, startsWith(i2.failed, "TN-13_GEOC_CSR_RL06.3.txt (" + id + "): "), i2.failed);
[~, i3] = verifyWarning(tc, @() shLowLevel.downloadData("loveNumbers", ...
    "loadLoveNumbers_ak135.txt", Dest = dst, BaseURL = mir, Quiet = true), id);
verifyNumElements(tc, i3.failed, 1);
[~, i4] = verifyWarning(tc, @() shLowLevel.downloadData("mascon", "x.nc", ...
    Dest = dst, BaseURL = mir, Quiet = true), id);
verifyEqual(tc, i4.failed, "x.nc (" + id + "): not in mirror: " ...
    + string(fullfile(mir, "x.nc")));
mkdir(fullfile(mir, 'basins'));
[~, i5] = verifyWarning(tc, @() shLowLevel.downloadData("gravis", "basins", ...
    Dest = dst, BaseURL = mir, Quiet = true), id);
verifyNumElements(tc, i5.failed, 3);
[f6, i6] = verifyWarning(tc, @() shLowLevel.downloadData("itsg", "2008-04", ...
    Release = "ITSG-Grace2018", Dest = dst, BaseURL = mir, Quiet = true), id);
verifyEmpty(tc, f6);
verifyEqual(tc, i6.missing, "2008-04");
verifyEmpty(tc, i6.failed);
end

function testU107OneFailureEntryFormat(tc)
%TESTU107ONEFAILUREENTRYFORMAT 10.7.0 (C-019): a file that fails its check
%   is "NAME (<identifier>): <message>" in every lane. Before, "ddk" and
%   "tn" wrote "NAME (<identifier>: <message>)".
td = shLowLevel.testDataDir();
mir = u107Folder(tc); dst = u107Folder(tc);
nmD = shLowLevel.ddkNames();
u107Bad(fullfile(mir, nmD(1)));
u107Bad(fullfile(mir, "TN-13_GEOC_JPL_RL06.3.txt"));
[~, i1] = shLowLevel.downloadData("ddk", 1, Dest = dst, BaseURL = mir, Quiet = true);
verifyTrue(tc, startsWith(i1.failed, nmD(1) + " (shLowLevel:readDDK:"), i1.failed);
verifyFalse(tc, endsWith(i1.failed, ")"), i1.failed);
[~, i2] = shLowLevel.downloadData("tn", "JPL", TN14 = false, Dest = dst, ...
    BaseURL = mir, Quiet = true);
verifyTrue(tc, startsWith(i2.failed, ...
    "TN-13_GEOC_JPL_RL06.3.txt (shLowLevel:readTN13:noData): No GRCOF2"), i2.failed);
verifyEqual(tc, numel(dir(fullfile(dst, '*.part'))), 0);
verifyTrue(tc, isfolder(td));
end

function testU107FailedRefreshKeepsAndRechecks(tc)
%TESTU107FAILEDREFRESHKEEPSANDRECHECKS 10.7.0 (C-019): a refresh that fails
%   warns updateFailed ("NAME: message") in every lane, keeps the file on
%   disk and checks it again: kept (info.skipped) when it passes, in
%   info.failed with the re-check's identifier when it does not ("itsg":
%   info.missing). Before, only "tn" checked again, "tn" and "itsg" warned
%   nothing, and "ddk" warned "DDKk: message".
td = shLowLevel.testDataDir();
good = fullfile(td, 'Wbd_2-120.a_1d12p_4');
mir = u107Folder(tc); dst = u107Folder(tc);
nmD = shLowLevel.ddkNames();
u107Bad(fullfile(mir, nmD(5))); u107Bad(fullfile(mir, nmD(6)));
copyfile(good, fullfile(dst, nmD(5)));               % passes the re-check
u107Bad(fullfile(dst, nmD(6)));                      % does not
[f, i] = verifyWarning(tc, @() shLowLevel.downloadData("ddk", [5 6], Dest = dst, ...
    BaseURL = mir, Update = true, Quiet = true), 'shLowLevel:downloadData:updateFailed');
verifyEqual(tc, f, string(fullfile(dst, nmD(5))));
verifyEqual(tc, i.skipped, f);
verifyEmpty(tc, i.updated);
verifyTrue(tc, startsWith(i.failed, nmD(6) + " (shLowLevel:readDDK:"), i.failed);
verifyTrue(tc, isfile(fullfile(dst, nmD(6))));       % never deleted
verifyEqual(tc, numel(dir(fullfile(dst, '*.part'))), 0);
% the warning text is "NAME: message"
w = evalc(['warning(''off'', ''backtrace''); shLowLevel.downloadData("ddk", 6, ' ...
    'Dest = dst, BaseURL = mir, Update = true, Quiet = true);']);
verifyTrue(tc, contains(w, "Warning: " + nmD(6) + ": Expected"), w);
% itsg: the same; a failed re-check books the month as missing
src = fullfile(td, 'ITSG-Grace2018_n60_2008-04.gfc');
m96 = fullfile(mir, 'ITSG-Grace2018', 'monthly', 'monthly_n96'); mkdir(m96);
f96 = @(m) "ITSG-Grace2018_n96_2008-" + m + ".gfc";
u107Bad(fullfile(m96, f96("04"))); u107Bad(fullfile(m96, f96("05")));
copyfile(src, fullfile(dst, f96("04")));
u107Bad(fullfile(dst, f96("05")));
[f2, i2] = verifyWarning(tc, @() shLowLevel.downloadData("itsg", ...
    ["2008-04", "2008-05"], Release = "ITSG-Grace2018", Dest = dst, BaseURL = mir, ...
    Update = true, Quiet = true), 'shLowLevel:downloadData:updateFailed');
verifyEqual(tc, f2, string(fullfile(dst, f96("04"))));
verifyEqual(tc, i2.skipped, f2);
verifyEqual(tc, i2.missing, "2008-05");
verifyTrue(tc, isfile(fullfile(dst, f96("05"))));
end

function testU107SkippedFileIsNotRead(tc)
%TESTU107SKIPPEDFILEISNOTREAD 10.7.0 (C-019): without Update a file on disk
%   is skipped unread in every lane, a corrupt one too. Before, "tn" parsed
%   it again and reported a parse failure (tnFailed).
mir = u107Folder(tc); dst = u107Folder(tc);
u107Bad(fullfile(dst, "TN-13_GEOC_CSR_RL06.3.txt"));
u107Bad(fullfile(dst, "TN-14_C30_C20_SLR_GSFC.txt"));
[f, i] = verifyWarningFree(tc, @() shLowLevel.downloadData("tn", "CSR", ...
    Dest = dst, BaseURL = mir, Quiet = false));
verifyNumElements(tc, f, 2);
verifyEqual(tc, i.skipped, f);
verifyEmpty(tc, i.failed);
end

function testU107SameProgressLines(tc)
%TESTU107SAMEPROGRESSLINES 10.7.0 (C-019): every lane prints
%   "  fetching NAME ..." (or "  updating NAME ...") before each transfer
%   and nothing for a skipped file. Before, each lane had its own line
%   ("fetching DDKk (NAME, ~10 MB)...", "fetching CSR mascons NAME ...",
%   "fetching GravIS NAME ...", "fetched NAME" after the transfer for
%   "loveNumbers" and "itsg").
td = shLowLevel.testDataDir();
mir = u107Folder(tc); dst = u107Folder(tc); %#ok<NASGU> evalc reads it
nmD = shLowLevel.ddkNames();
copyfile(fullfile(td, 'Wbd_2-120.a_1d12p_4'), fullfile(mir, nmD(3)));
copyfile(fullfile(td, 'loadLoveNumbers_Gegout97.txt'), mir);
nc = fullfile(mir, "m.nc");
nccreate(char(nc), 'v', 'Dimensions', {'n', 2}); ncwrite(char(nc), 'v', [1 2]);
t1 = evalc('shLowLevel.downloadData("ddk", 3, Dest = dst, BaseURL = mir);');
verifyTrue(tc, startsWith(t1, "  fetching " + nmD(3) + " ..." + newline), t1);
t2 = evalc(['shLowLevel.downloadData("loveNumbers", "loadLoveNumbers_Gegout97.txt",' ...
    ' Dest = dst, BaseURL = mir);']);
verifyTrue(tc, startsWith(t2, "  fetching loadLoveNumbers_Gegout97.txt ..." + newline), t2);
t3 = evalc('shLowLevel.downloadData("mascon", "m.nc", Dest = dst, BaseURL = mir);');
verifyTrue(tc, startsWith(t3, "  fetching m.nc ..." + newline), t3);
t4 = evalc(['shLowLevel.downloadData("mascon", "m.nc", Dest = dst, BaseURL = mir, ' ...
    'Update = true);']);
verifyTrue(tc, startsWith(t4, "  updating m.nc ..." + newline), t4);
t5 = evalc('shLowLevel.downloadData("mascon", "m.nc", Dest = dst, BaseURL = mir);');
verifyTrue(tc, startsWith(t5, "downloadData mascon: 0 fetched"), t5);
end

% ------------------------------------------------------------- helpers
function d = u107Folder(tc)
%U107FOLDER A fresh temporary folder, removed when the test ends.
d = string(tempname); mkdir(d);
tc.addTeardown(@() rmdir(d, 's'));
end

function u107Bad(f)
%U107BAD Write a file that is no product of any lane.
fid = fopen(f, 'w'); fprintf(fid, 'not a product file\n'); fclose(fid);
end

% ------------------------------------------------------- 11.0.0: removed names
% A removed option name that is not a prefix of a remaining one fails with
% MATLAB's own unknown-argument error (MATLAB:TooManyInputs). A removed name
% that IS such a prefix would be taken silently as the longer option, so it
% stays declared, without a default, only to raise <pkg>:<function>:removedName.

function testV11NormalFieldA(testCase)
%TESTV11NORMALFIELDA normalFieldCS a (a prefix of AngularVelocity) raises
%   removedName for any value; AngularVelocity itself is unaffected.
verifyError(testCase, @() shLowLevel.normalFieldCS(8, a = 6378136), ...
    'shLowLevel:normalFieldCS:removedName');
% any value reaches the error (no validator on the tombstone)
verifyError(testCase, @() shLowLevel.normalFieldCS(8, a = "x"), ...
    'shLowLevel:normalFieldCS:removedName');
% the exact match wins: a is not read as AngularVelocity
[~, info] = shLowLevel.normalFieldCS(8, AngularVelocity = 7.2921e-5);
verifyEqual(testCase, info.omega, 7.2921e-5);
end

function testV11NormalFieldF(testCase)
%TESTV11NORMALFIELDF normalFieldCS f (a prefix of Flattening) raises removedName.
verifyError(testCase, @() shLowLevel.normalFieldCS(8, f = 1/298.25), ...
    'shLowLevel:normalFieldCS:removedName');
end

function testV11NormalFieldOmegaUnknown(testCase)
%TESTV11NORMALFIELDOMEGAUNKNOWN normalFieldCS omega is no prefix: MATLAB refuses it.
verifyError(testCase, @() shLowLevel.normalFieldCS(8, omega = 7.2921e-5), ...
    'shLowLevel:options:unknownName');
end

function testV11BprCompareG(testCase)
%TESTV11BPRCOMPAREG bprCompare G (a prefix of Gravity) raises removedName.
t = (2003:1/12:2006)';
obp.lat = (-10:5:10)'; obp.lon = (0:5:20)'; obp.epochs = t;
obp.grid = repmat(reshape(sin(2 * pi * t), 1, 1, []), 5, 5, 1);
st = struct('lat', 1, 'lon', 6, 'epochs', t, 'value', sin(2 * pi * t));
verifyError(testCase, @() shLowLevel.bprCompare(obp, st, G = 9.81), ...
    'shLowLevel:bprCompare:removedName');
verifyError(testCase, @() shLowLevel.bprCompare(obp, st, G = -1), ...
    'shLowLevel:bprCompare:removedName');
end

function testV11DesignFilterKaula(testCase)
%TESTV11DESIGNFILTERKAULA designFilter Kaula (a prefix of KaulaRMS) raises
%   removedName.
sc = 1e-11 * ones(11);
verifyError(testCase, @() shLowLevel.designFilter(sc, sc, Kaula = 1e-6), ...
    'shLowLevel:designFilter:removedName');
verifyError(testCase, @() shLowLevel.designFilter(sc, sc, Kaula = -1), ...
    'shLowLevel:designFilter:removedName');
end

function testV11GaussianWeightsR(testCase)
%TESTV11GAUSSIANWEIGHTSR shGaussianWeights R (a prefix of RadiusKm) raises
%   removedName.
verifyError(testCase, @() shLowLevel.shGaussianWeights(60, 400, R = 6371), ...
    'shLowLevel:shGaussianWeights:removedName');
% RadiusKm still works and is not ambiguous with R
verifyEqual(testCase, shLowLevel.shGaussianWeights(60, 400, RadiusKm = 6378.1363), ...
    shLowLevel.shGaussianWeights(60, 400));
end

function testV11GaussianFilterR(testCase)
%TESTV11GAUSSIANFILTERR shGaussianFilter R raises removedName once, from the
%   function the user called, with the documented message.
C = randn(31);
try
    shLowLevel.shGaussianFilter(C, C, 300, R = 6371);
    ME = [];
catch ME
end
verifyNotEmpty(testCase, ME);
verifyEqual(testCase, ME.identifier, 'shLowLevel:shGaussianFilter:removedName');
verifyEqual(testCase, ME.message, 'R was removed in 11.0.0; use RadiusKm.');
verifyEmpty(testCase, ME.cause);
verifyEqual(testCase, ME.stack(1).name, 'shGaussianFilter');
[Cf, ~, Wn] = shLowLevel.shGaussianFilter(C, C, 300, RadiusKm = 6371);
verifyEqual(testCase, Wn, shLowLevel.shGaussianWeights(30, 300, RadiusKm = 6371));
verifyEqual(testCase, Cf, C .* Wn);
end

function testV11BackgroundErrorCovShrinkRemoved(testCase)
%TESTV11BACKGROUNDERRORCOVSHRINKREMOVED Shrink is not taken as a prefix of
%   Shrinkage: it raises removedName.
verifyError(testCase, @() shLowLevel.backgroundErrorCov([], [], Shrink = 0.3), ...
    'shLowLevel:backgroundErrorCov:removedName');
end

function testV11DownloadDataPauseRemoved(testCase)
%TESTV11DOWNLOADDATAPAUSEREMOVED Pause is not taken as a prefix of PauseSec:
%   it raises removedName before anything touches the network or disk.
verifyError(testCase, @() shLowLevel.downloadData("tn", Pause = 1), ...
    'shLowLevel:downloadData:removedName');
end

function testV11SubtractNormalFieldRemovedA(tc)
%TESTV11SUBTRACTNORMALFIELDREMOVEDA the class wrapper keeps the a guard.
verifyError(tc, @() v11Field().subtractNormalField(a = 6378137), ...
    'shCoefficients:subtractNormalField:removedName');
end

function testV11SubtractNormalFieldRemovedF(tc)
%TESTV11SUBTRACTNORMALFIELDREMOVEDF the class wrapper keeps the f guard.
verifyError(tc, @() v11Field().subtractNormalField(f = 1/298.257), ...
    'shCoefficients:subtractNormalField:removedName');
end

function testV11DesignFilterRemovedKaula(tc)
%TESTV11DESIGNFILTERREMOVEDKAULA the class wrapper keeps the Kaula guard.
verifyError(tc, @() v11Field().designFilter(Kaula = 1e-6), ...
    'shCoefficients:designFilter:removedName');
end

function testV11BackgroundErrorCovRemovedShrink(tc)
%TESTV11BACKGROUNDERRORCOVREMOVEDSHRINK the class wrapper keeps the Shrink guard.
verifyError(tc, @() v11Series(12).backgroundErrorCov(v11Series(12), Shrink = 0.2), ...
    'shSeries:backgroundErrorCov:removedName');
end

function testV11SeriesObjectArrayRefusesOptions(tc)
%TESTV11SERIESOBJECTARRAYREFUSESOPTIONS D-009: the object-array form refuses
%   name-value options instead of ignoring them.
arr = [v11Field(); v11Field()];
verifyError(tc, @() shSeries(arr, GM = 3.9e14), 'shSeries:shSeries:badInput');
end

function testV11GridHandoverBadMeta(tc)
%TESTV11GRIDHANDOVERBADMETA D-007: META must carry exactly the ten fields;
%   a missing one and an unknown one are each refused with badMeta, and the
%   exact set is accepted.
Z = zeros(2, 3); lat = [-45 45]; lon = [0 120 240];
meta = struct("units", "m", "latType", "geodetic", "quantity", "ewh", ...
    "productType", "GSM", "name", "", "epoch", 2008.29, "c00", 0, ...
    "history", string.empty(0, 1), "nmax", 6, "nmin", 0);
b = shLowLevel.gridHandover(Z, lat, lon, meta);
verifyEqual(tc, b.FieldKind, "anomaly");
verifyError(tc, @() shLowLevel.gridHandover(Z, lat, lon, rmfield(meta, 'nmin')), ...
    'shLowLevel:gridHandover:badMeta');
extra = meta; extra.Epoch = 2008.29;           % the output's spelling, not META's
verifyError(tc, @() shLowLevel.gridHandover(Z, lat, lon, extra), ...
    'shLowLevel:gridHandover:badMeta');
end

function g = v11Field()
%V11FIELD A small full field with sigmas at nmax 8.
rng(42);
C = tril(randn(9)) * 1e-9; S = tril(randn(9), -1) * 1e-9; C(1,1) = 1;
g = shCoefficients(C, S, Epoch = 2008.29, ProductType = "GSM", ...
    SigmaC = tril(ones(9)) * 1e-11, SigmaS = tril(ones(9), -1) * 1e-11);
end

function ts = v11Series(T)
%V11SERIES A T-epoch monthly series of scaled copies of v11Field.
arr = shCoefficients.empty(0, 1);
g = v11Field();
for k = 1:T
    arr(k, 1) = shCoefficients(g.C * (1 + k / 100), g.S, Epoch = 2005 + k / 12);
end
ts = shSeries(arr);
end

function testEveryTierPrefixMatchesATest(testCase)
% 12.3.2 (CI_GUIDE D-27): every prefix of tests/shxTestTier.m names at
% least one test, so a renamed test cannot leave a dead entry that moves
% nothing - and every speed entry names no correctness test except the one
% opt-in study, so a slow correctness test cannot leave the fast tier by
% being listed.
names = strings(1, 0);
for s = ["testCorrectness" "testContract" "testRobustness" "testScience" ...
        "testPerformance"]
    names = [names, string({testsuite(char(s)).Name})]; %#ok<AGROW>
end
for tier = ["realdata" "speed"]
    for p = shxTestTier(tier)
        verifyTrue(testCase, any(startsWith(names, p)), ...
            sprintf('%s prefix "%s" matches no test', tier, p));
    end
end
inSpeed = names(startsWith(names, shxTestTier("speed")));
verifyEqual(testCase, inSpeed(~startsWith(inSpeed, "testPerformance/")), ...
    "testRobustness/testRegionalClosedLoopAtFullSize", ...
    'only testPerformance and the opt-in full-size closed loop are speed');
verifyFalse(testCase, any(startsWith(names, shxTestTier("realdata")) & ...
    startsWith(names, shxTestTier("speed"))), 'a test is in two tiers');
end

function testSharedStateWritersRunSerially(testCase)
% 12.3.2: the test entry point (runTest_shAnalysis) runs a test serially when it writes what every worker
% shares; shxWritesSharedState decides, through local functions at any
% depth, comments removed. Fault-injected by construction: each writer is
% one case, and the plain test next to them must stay parallel.
d = tempname; mkdir(d);
cleanup = onCleanup(@() rmdir(d, 's')); %#ok<NASGU>
f = fullfile(d, 'tFake.m');
lines = [
    "function tests = tFake"
    "tests = functiontests(localfunctions);"
    "end"
    "function testDirect(tc)"
    "setpref('g', 'n', 1);"
    "end"
    "function testViaHelper(tc)"
    "a = helperOne(tc);"
    "end"
    "function testTwoDeep(tc)"
    "helperTwo();"
    "end"
    "function testPool(tc)"
    "p = shxTempDataPool(tc, 'x');"
    "end"
    "function testSetup(tc)"
    "s = setup_shAnalysis(DryRun = true);"
    "end"
    "function testCommentOnly(tc)"
    "x = 1; % setpref('g', 'n', 1) would write"
    "end"
    "function testPlain(tc)"
    "x = helperPure();"
    "end"
    "function a = helperOne(tc)"
    "a = 1; rmpref('g', 'n');"
    "end"
    "function helperTwo()"
    "helperThree();"
    "end"
    "function helperThree()"
    "savepath;"
    "savepath(fullfile(tempdir, 'p.m'));"
    "end"
    "function x = helperPure()"
    "x = 2;"
    "end"];
writelines(lines, f);
procs = ["testDirect" "testViaHelper" "testTwoDeep" "testPool" ...
    "testSetup" "testCommentOnly" "testPlain"];
verifyEqual(testCase, shxWritesSharedState(f, procs), ...
    [true true true true true false false]);
% a classdef file is judged whole
c = fullfile(d, 'tClass.m');
writelines(["classdef tClass < matlab.unittest.TestCase"
    "methods (Test)"
    "function a(tc), x = 1; end"
    "function b(tc), addpref('g', 'n', 1); end"
    "end"
    "end"], c);
verifyEqual(testCase, shxWritesSharedState(c, ["a" "b"]), [true true]);
% the real suite: a test that writes the pool preference is serial, a
% plain test of the file is not (this test is serial: its literals count)
real = fullfile(testCase.TestData.root, 'tests', 'testContract.m');
verifyEqual(testCase, shxWritesSharedState(real, ...
    ["testDataFolderResolvesThePool" "testEveryTierPrefixMatchesATest"]), ...
    [true false]);
end

% ---- v13.0.0: the unified setup, test entry point and absolute paths ----
function testReadersTakeAbsolutePathsOnly(testCase)
%TESTREADERSTAKEABSOLUTEPATHSONLY v13.0.0 (docs/DATA_POOL.md section 1):
%   a reader is given its FILE as an absolute path or as a bare file
%   name which() finds on the MATLAB path - the current folder included,
%   which MATLAB searches first (Matthias, 2026-12-11: "A filename on the
%   Matlab path shall be fine"). A bare name is read from that one full
%   path; a name with a folder part, a drive-relative name, "~", "" and
%   a bare name nowhere on the path are refused with the reader's own
%   pathNotAbsolute. FOLDERS stay absolute: a series folder, a wildcard
%   pattern and DataPool are refused relative. The test runs inside the
%   excerpt folder, so every bare name below is found there.
d = testCase.TestData.dataDir;
old = cd(d); back = onCleanup(@() cd(old)); %#ok<NASGU>
gfc = "ITSG-Grace2018_n60_2008-04.gfc";
assertTrue(testCase, isfile(gfc), 'the excerpt must be in the current folder');
% a bare name on the path reads the same file as its full path
verifyEqual(testCase, shLowLevel.shReadGFC(gfc), ...
    shLowLevel.shReadGFC(fullfile(d, gfc)));
g = shCoefficients.read(gfc);
verifyEqual(testCase, g.C, shCoefficients.read(fullfile(d, gfc)).C);
tn = "TN-14_C30_C20_SLR_GSFC.txt";
verifyEqual(testCase, shLowLevel.readTN14(tn), shLowLevel.readTN14(fullfile(d, tn)));
verifyEqual(testCase, shLowLevel.readTN13("TN-13_GEOC_CSR_RL06.3.txt"), ...
    shLowLevel.readTN13(fullfile(d, "TN-13_GEOC_CSR_RL06.3.txt")));
snx = "ITSG-Grace2018_n96_2008-04_head12.snx";
verifyEqual(testCase, shLowLevel.readSINEX(snx).x, ...
    shLowLevel.readSINEX(fullfile(d, snx)).x);
verifyEqual(testCase, shLowLevel.readLoveNumbers("loadLoveNumbers_Gegout97.txt").kn, ...
    shLowLevel.readLoveNumbers(fullfile(d, "loadLoveNumbers_Gegout97.txt")).kn);
nm = shLowLevel.ddkNames();
verifyEqual(testCase, shLowLevel.readDDK(nm(3)).blocks, ...
    shLowLevel.readDDK(fullfile(d, char(nm(3)))).blocks);
% a bare name nowhere on the path, and every name with a folder part
verifyError(testCase, @() shLowLevel.shReadGFC("zz_no_such_file.gfc"), ...
    'shLowLevel:shReadGFC:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readSHM("zz_no_such_GSM-2_x.gz"), ...
    'shLowLevel:readSHM:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readSINEX("./" + snx), ...
    'shLowLevel:readSINEX:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readTN13("./TN-13_GEOC_CSR_RL06.3.txt"), ...
    'shLowLevel:readTN13:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readLoveNumbers( ...
    "./loadLoveNumbers_Gegout97.txt"), ...
    'shLowLevel:readLoveNumbers:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readMascon("zz_no_such_mascon.nc"), ...
    'shLowLevel:readMascon:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readGrid("zz_no_such_grid.nc"), ...
    'shLowLevel:readGrid:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.readDDK("./" + nm(3)), ...
    'shLowLevel:readDDK:pathNotAbsolute');
for rel = ["./" + tn, "..\" + tn, "sub/" + tn, "C:" + tn, "~/" + tn, ""]
    verifyError(testCase, @() shLowLevel.readTN14(rel), ...
        'shLowLevel:readTN14:pathNotAbsolute', "<" + rel + ">");
end
% folders stay absolute: a series folder, a pattern, DataPool
verifyError(testCase, @() shLowLevel.seriesFiles("."), ...
    'shLowLevel:seriesFiles:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.seriesFiles(d, DataPool = "pool"), ...
    'shLowLevel:seriesFiles:pathNotAbsolute');
verifyError(testCase, @() shSeries.fromFolder("."), ...
    'shSeries:read:pathNotAbsolute');
verifyError(testCase, @() shSeries.read("ITSG-Grace*_n60_*.gfc"), ...
    'shSeries:read:pathNotAbsolute');
% a basin file: absolute, a shipped name, else a bare name on the path;
% a name with a folder part is not resolved
tmp = tempname; mkdir(tmp); c2 = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
copyfile(fullfile(char(shLowLevel.shippedGravisFolder()), 'basins_rivbas.json'), ...
    fullfile(tmp, 'mine.json'));
cd(tmp);
ref = shLowLevel.readBasin("Elbe");           % the shipped file, by name
[la, lo] = ndgrid(48:0.5:54, 8:0.5:16);
for f = ["mine.json", string(fullfile(tmp, 'mine.json'))]
    reg = shLowLevel.readBasin("Elbe", File = f);
    verifyEqual(testCase, reg(la, lo), ref(la, lo), f);
end
verifyGreaterThan(testCase, nnz(ref(la, lo)), 0);
verifyError(testCase, @() shLowLevel.readBasin("Elbe", File = "./mine.json"), ...
    'shLowLevel:readBasin:missingFile');
end

function testDownloadDataNeedsADataPool(testCase)
%TESTDOWNLOADDATANEEDSADATAPOOL v13.0.0: shLowLevel.downloadData is told
%   where the files go - DataPool, the pool's existing root, or Dest -
%   and looks no pool up: with DATAPOOL set and neither given, every
%   product refuses (noDataPool) and nothing is written. A relative
%   DataPool or Dest is refused, and a pool root that does not exist is
%   refused and not made. With the pool given, a product lands in its
%   folder below <pool>/GravityField.
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
pool = string(fileparts(df));
for p = ["itsg", "icgem", "tn", "ddk", "gax", "gravis", "loveNumbers", ...
        "mascon", "all"]
    verifyError(testCase, @() shLowLevel.downloadData(p, Quiet = true), ...
        'shLowLevel:downloadData:noDataPool', p);
end
verifyError(testCase, @() shLowLevel.downloadData("tn", Check = true), ...
    'shLowLevel:downloadData:noDataPool');
d0 = dir(pool);
verifyEmpty(testCase, setdiff({d0.name}, {'.', '..'}), 'nothing was written');
verifyError(testCase, @() shLowLevel.downloadData("tn", DataPool = "pool"), ...
    'shLowLevel:downloadData:pathNotAbsolute');
verifyError(testCase, @() shLowLevel.downloadData("tn", Dest = "out"), ...
    'shLowLevel:downloadData:pathNotAbsolute');
gone = fullfile(pool, "nothing");
verifyError(testCase, @() shLowLevel.downloadData("tn", DataPool = gone), ...
    'shLowLevel:downloadData:poolNotFolder');
verifyFalse(testCase, isfolder(gone), 'the pool root is never created');
% with the pool: the DDK lane, from a local mirror, into <pool>/GravityField/DDK
mir = tempname; mkdir(mir); c2 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
nm = shLowLevel.ddkNames();
copyfile(fullfile(testCase.TestData.dataDir, char(nm(3))), mir);
setenv('DATAPOOL', '');                  % and without the variable
[f, info] = shLowLevel.downloadData("ddk", 3, DataPool = pool, ...
    BaseURL = mir, Quiet = true);
verifyEqual(testCase, f, string(fullfile(df, 'DDK', char(nm(3)))));
verifyEqual(testCase, info.dest, string(fullfile(df, 'DDK')));
verifyTrue(testCase, isfile(f));
C = shLowLevel.dataCatalogue(DataPool = pool);
verifyTrue(testCase, C([C.id] == "ddk").present);
W = shLowLevel.readDDK("DDK3", DDKFolder = info.dest);
verifyEqual(testCase, W.nmax, 30);       % the excerpt, cut to degree 30
end

function testRunTestIsTheOneTestEntryPoint(testCase)
%TESTRUNTESTISTHEONETESTENTRYPOINT v13.0.0: setup_shAnalysis.m and
%   runTest_shAnalysis.m exist once, in the toolbox root, and the names
%   they replace are gone. The entry point refuses an unknown tier (the
%   old tiers included), a pool with the fast tier, and a pool that is
%   relative or missing - before anything runs. Read from the source:
%   it calls the setup without saving and puts the path and DATAPOOL
%   back; and no file of the toolbox reads or writes a preference or an
%   environment variable, but for the pool helper and the entry point,
%   which read DATAPOOL.
root = testCase.TestData.root;
d = [dir(fullfile(root, '*.m')); dir(fullfile(root, '+shLowLevel', '**', '*.m')); ...
     dir(fullfile(root, 'tests', '*.m')); dir(fullfile(root, 'tools', '**', '*.m'))];
names = string({d.name}); folders = string({d.folder});
for n = ["setup_shAnalysis.m", "runTest_shAnalysis.m"]
    verifyEqual(testCase, folders(names == n), string(root), n);
end
verifyFalse(testCase, any(ismember(lower(names), ["runalltests.m", ...
    "run_all_tests.m", "shanalysis_setup.m", "install_shanalysis.m"])));
verifyError(testCase, @() runTest_shAnalysis("speed"), 'shAnalysis:runTest:badTier');
verifyError(testCase, @() runTest_shAnalysis("all"), 'shAnalysis:runTest:badTier');
verifyError(testCase, @() runTest_shAnalysis("fast", DataPool = tempdir), ...
    'shAnalysis:runTest:poolWithFast');
verifyError(testCase, @() runTest_shAnalysis("deep", DataPool = "pool"), ...
    'shAnalysis:runTest:pathNotAbsolute');
verifyError(testCase, @() runTest_shAnalysis("deep", ...
    DataPool = fullfile(tempname, 'nothing')), 'shAnalysis:runTest:poolNotFolder');
strip = @(f) regexprep(fileread(f), '%[^\n]*', '');
code = strip(fullfile(root, 'runTest_shAnalysis.m'));
verifyTrue(testCase, contains(code, "setup_shAnalysis(Save = false, Docs = false"));
verifyTrue(testCase, contains(code, "path(path0)") && ...
    contains(code, "setenv('DATAPOOL', pool0)"));
lib = d(startsWith(folders, fullfile(root, '+shLowLevel')) | folders == string(root));
for k = 1:numel(lib)
    c = strip(fullfile(lib(k).folder, lib(k).name));
    verifyEmpty(testCase, regexp(c, '\<(getpref|setpref|ispref|addpref|rmpref)\s*\(', ...
        'match', 'once'), lib(k).name + " touches a preference");
    if ~ismember(lib(k).name, {'dataPool.m', 'runTest_shAnalysis.m'})
        verifyEmpty(testCase, regexp(c, '\<(getenv|setenv)\s*\(', 'match', 'once'), ...
            lib(k).name + " touches an environment variable");
    end
end
verifyEqual(testCase, numel(regexp(strip(fullfile(root, '+shLowLevel', ...
    'dataPool.m')), 'getenv\(''(\w+)''\)', 'tokens')), 2, ...
    'dataPool reads DATAPOOL, twice, and nothing else');
end

function testU142DegreeToRangingRefusals(testCase)
%TESTU142DEGREETORANGINGREFUSALS 14.2.0: degreeToRanging refuses degrees that
%   are not integers >= 1 and a pair that cannot be, and keeps the order.
f = @(n, r, s) shLowLevel.degreeToRanging(n, r, s, 3.986004415e14, 6378136.3);
for n = {0, 2.5, NaN, [3 -1]}
    verifyError(testCase, @() f(n{1}, 6.87e6, 2e5), 'shLowLevel:degreeToRanging:badDegree');
end
verifyError(testCase, @() f(2, 6.3e6, 2e5), 'shLowLevel:degreeToRanging:badGeometry');
verifyError(testCase, @() f(2, 6.87e6, 0), 'shLowLevel:degreeToRanging:badGeometry');
verifyError(testCase, @() f(2, 6.87e6, 2e7), 'shLowLevel:degreeToRanging:badGeometry');
T = f([5 2 5], 6.87e6, 2e5);
verifyEqual(testCase, T.degree, [5; 2; 5]);
verifyEqual(testCase, T.rangeRate(1), T.rangeRate(3));
verifyEqual(testCase, f(1, 6.87e6, 2e5).degree, 1);
end
