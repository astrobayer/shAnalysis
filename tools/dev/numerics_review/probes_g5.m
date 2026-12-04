classdef probes_g5 < matlab.unittest.TestCase
    %PROBES_G5 Numerics-review probes, group g5 (regional mass estimation).
    %   Defect probes FAIL on the reviewed code (8909131b, v9.3.1) and pass
    %   once fixed; claim probes pass when the claim holds.
    %   Run from g5 with the clone on the path (restoredefaultpath first).
    %   Developed by Matthias Weigelt with the help of Claude (Fable 5).

    properties
        rngState
        warnState
        nThreads
    end

    methods (TestMethodSetup)
        function saveState(tc)
            tc.rngState = rng;
            rng(1, 'twister');
            tc.warnState = warning;
            tc.nThreads = maxNumCompThreads;
        end
    end
    methods (TestMethodTeardown)
        function restoreState(tc)
            rng(tc.rngState);
            warning(tc.warnState);
            maxNumCompThreads(tc.nThreads);
        end
    end

    methods (Test)
        % ================================================ defect probes
        function N_g5_1_massIntegralUsesTheEwhRadius(tc)
            % gravisRegionChain>local_mass integrates EWH with Re = 6371 km
            % while the EWH kernel (kernelFactors 'ewh') defines the layer
            % on the sphere of radius opts.R = 6378136.3 m. Oracle
            % (derivation): mass = rho_w * R^2 * sum(m .* cos(lat)) dphi dlam
            % with the SAME R the synthesis used. Tolerance 1e-12 relative:
            % only summation order differs.
            lat = (-89.5:1:89.5)'; lon = (0.5:1:359.5)';
            [LO, LA] = meshgrid(lon, lat);
            tg = 0.01 * exp(-((LA - 72).^2 + (LO - 318).^2 / 4) / 30);   % m/yr
            S = struct('trendGrid', tg, 'lat', lat, 'lon', lon, 'sigTrend', NaN);
            warning('off', 'shLowLevel:leakageCorrect:unregularised');
            [gt, rep] = shLowLevel.greenlandChain("", "", kn = zeros(200, 1), ...
                TrendGrid = S, Filter = "none", NoiseLevel = 1e-6, MaxIter = 3, ...
                NeighbourBoxes = [], Quiet = true);
            R = 6378136.3;
            A = R^2 * cosd(LA) * deg2rad(1)^2;
            gtR = sum(rep.m(rep.mask) .* A(rep.mask)) * 1000 / 1e12;
            tc.log(1, sprintf('gt %.6f Gt/yr, with R %.6f, ratio %.6f', gt, gtR, gt / gtR));
            verifyEqual(tc, gt, gtR, 'RelTol', 1e-12, ...
                'mass integral must use the radius the EWH layer is defined on');
        end

        function N_g5_2_discrepancyReturnsTheStoppingIterate(tc)
            % Morozov's discrepancy principle returns the FIRST iterate
            % whose residual is <= Tau*delta. leakageCorrect tests the
            % residual of m_k and returns m_(k+1). Oracle: with a noise
            % level above the residual of m_0 the answer is m_0 itself, the
            % masked observation (exact, no tolerance).
            [lat, lon, ~, obs, mask, nmax] = capFixture(300);
            [m, info] = shLowLevel.leakageCorrect(obs, lat, lon, Filter = "gauss300", ...
                Mask = mask, Nmax = nmax, NoiseLevel = 1e3, Quiet = true);
            m0 = obs; m0(~mask) = 0;
            tc.log(1, sprintf('stoppedBy %s after %d iterations; max|m - m0| = %.3g m', ...
                info.stoppedBy, info.iterations, max(abs(m(:) - m0(:)))));
            % effect size on a realistic case: noise 2 %, Gain 1
            rng(3, 'twister');
            noise = 0.02 * max(abs(obs(:)));
            obsN = obs + noise * randn(size(obs));
            [mD, iD] = shLowLevel.leakageCorrect(obsN, lat, lon, Filter = "gauss300", ...
                Mask = mask, Nmax = nmax, NoiseLevel = noise, MaxIter = 400, Quiet = true);
            warning('off', 'shLowLevel:leakageCorrect:unregularised');
            if iD.iterations > 1
                mPrev = shLowLevel.leakageCorrect(obsN, lat, lon, Filter = "gauss300", ...
                    Mask = mask, Nmax = nmax, MaxIter = iD.iterations - 1, Tol = 1e-300, Quiet = true);
            else
                mPrev = obsN; mPrev(~mask) = 0;
            end
            w = cosd(repmat(lat, 1, numel(lon)));
            mn = @(f) sum(f(mask) .* w(mask)) / sum(w(mask));
            tc.log(1, sprintf(['realistic: k* = %d; basin-mean error m_(k*) %.4f, ' ...
                'm_(k*-1) %.4f (truth 1); field RMS error %.4f vs %.4f'], iD.iterations, ...
                mn(mD) - 1, mn(mPrev) - 1, rms(mD(mask) - 1), rms(mPrev(mask) - 1)));
            verifyEqual(tc, info.stoppedBy, "discrepancy");
            verifyEqual(tc, m, m0, ...
                'the discrepancy principle must return the iterate it tested');
        end

        function R_g5_3_hydroExtremeIndexOneGapBlanksTheSeries(tc)
            % One NaN epoch in a basin series: the linear detrend (A \ X')
            % turns the WHOLE series into NaN, silently. Oracle: a gap may
            % blank its own epoch (or be refused with an error), never all.
            T = 120; ep = 2003 + ((0:T-1)' + 0.5) / 12;
            x = sin(2 * pi * ep) + 0.1 * randn(T, 1);
            x(50) = NaN;
            warning('off', 'shLowLevel:hydroExtremeIndex:shortMonths');
            try
                Z = shLowLevel.hydroExtremeIndex(x, ep);
            catch me
                tc.log(1, "refused: " + me.identifier);
                return
            end
            tc.log(1, sprintf('%d of %d outputs NaN for 1 NaN input', nnz(isnan(Z)), T));
            verifyLessThanOrEqual(tc, nnz(isnan(Z)), 1, ...
                'one gap must not blank every epoch without an error');
        end

        function R_g5_4_hydroExtremeIndexMonthStartEpochs(tc)
            % Calendar month from a decimal year is 1 + floor(mod(t,1)*12),
            % i.e. 12 equal bins of 30.44 d. Epochs at the FIRST day of a
            % month (a common decimal-year convention) fall one bin early
            % from March on: 1 Mar = day 60 -> 59/365*12 = 1.94 -> bin 2.
            % Oracle: 10 years of month-start epochs give 10 samples per
            % calendar month (exact count).
            ep = []; for y = 2003:2012, for m = 1:12
                d0 = datetime(y, m, 1); ep(end + 1, 1) = y + (day(d0, 'dayofyear') - 1) / ...
                    (365 + (mod(y, 4) == 0)); end, end %#ok<AGROW>
            warning('off', 'shLowLevel:hydroExtremeIndex:shortMonths');
            [~, info] = shLowLevel.hydroExtremeIndex(sin(2 * pi * ep), ep);
            tc.log(1, sprintf('nPerMonth = %s', mat2str(info.nPerMonth')));
            verifyEqual(tc, info.nPerMonth', 10 * ones(1, 12));
        end

        % ============================================== closed loop
        function E_g5_closedLoopCapStageAttribution(tc)
            % Known truth: a 1 m EWH spherical cap (radius 6 deg at 50N
            % 20E). Oracle: closed-form cap coefficients (Legendre
            % P_(n-1) - P_(n+1)), mass rho_w R^2 2pi (1 - cos a). Stages are
            % swapped for exact counterparts one at a time to attribute
            % the error. Logged numbers are the result; the asserts are the
            % physical bounds stated next to each.
            [lat, lon, ~, obs, mask, nmax, Cs, Ss, kn] = capFixture(300);
            R = 6378136.3; GM = 3.986004415e14; a = 6;
            truthMass = 1000 * R^2 * 2 * pi * (1 - cosd(a)) / 1e12;          % Gt
            w = cosd(repmat(lat, 1, numel(lon)));
            mn = @(f) sum(f(mask) .* w(mask)) / sum(w(mask));
            gtR = @(f) sum(f(mask) .* R^2 .* w(mask)) * deg2rad(1)^2 * 1000 / 1e12;
            gtRe = @(f) sum(f(mask) .* 6371e3^2 .* w(mask)) * deg2rad(1)^2 * 1000 / 1e12;
            E0 = shLowLevel.shSynthesis(Cs, Ss, GM, R, lat, lon, 'Quantity', 'ewh', 'kn', kn, 'Nmin', 0);
            % toolbox analysis of a 0.5-deg indicator grid instead of the oracle
            latH = (-89.75:0.5:89.75)'; lonH = (0.25:0.5:359.75)';
            [LOH, LAH] = meshgrid(lonH, latH);
            capH = double(capTest(LAH, LOH, a));
            [Ca, Sa] = shLowLevel.shAnalysisGrid(capH, latH, lonH, nmax, Quantity = 'ewh', kn = kn);
            Ea = shLowLevel.shSynthesis(Ca, Sa, GM, R, lat, lon, 'Quantity', 'ewh', 'kn', kn, 'Nmin', 0);
            warning('off', 'shLowLevel:leakageCorrect:unregularised');
            [mL, iL] = shLowLevel.leakageCorrect(obs, lat, lon, Filter = "gauss300", ...
                Mask = mask, Nmax = nmax, Gain = 2, MaxIter = 2000, Tol = 1e-7, Quiet = true);
            % exact leakage step: invert the TRUNCATED field (no filter)
            [mT, iT] = shLowLevel.leakageCorrect(E0, lat, lon, Filter = "none", ...
                Mask = mask, Nmax = nmax, Gain = 1, MaxIter = 2000, Tol = 1e-7, Quiet = true);
            % gridScaling from the truth pattern itself (best case)
            capG = double(mask);
            k = shLowLevel.gridScaling(repmat(capG, 1, 1, 3) .* reshape([1 2 3], 1, 1, 3), ...
                lat, lon, Filter = "gauss300", Nmax = nmax, Quiet = true);
            kc = k; kc(isnan(kc)) = 0;
            % basin kernel route (kernel x EWH coefficients)
            idx = shLowLevel.shIndex(nmax, Nmin = 0);
            [b, bi] = shLowLevel.basinKernel(idx, @(la, lo) double(capTest(la, lo, a)));
            kf = shLowLevel.kernelFactors('ewh', nmax, GM, R, kn = kn); kf = kf(:);
            xE = shLowLevel.vecFromCS(Cs .* kf, Ss .* kf, idx);
            wg = shLowLevel.shGaussianWeights(nmax, 300); wg = wg(:);
            xEf = shLowLevel.vecFromCS(Cs .* kf .* wg, Ss .* kf .* wg, idx);
            xS = shLowLevel.vecFromCS(Cs, Ss, idx);
            rows = {
                'truth (cap, 1 m)', 1, truthMass
                'oracle coeffs, nmax 60, no filter (truncation)', mn(E0), gtR(E0)
                'toolbox analysis of 0.5deg grid, no filter', mn(Ea), gtR(Ea)
                'oracle + gauss300 (filtered, uncorrected)', mn(obs), gtR(obs)
                'leakageCorrect(gauss300, exact mask, Tol 1e-7)', mn(mL), gtR(mL)
                'leakageCorrect(none) on the truncated field', mn(mT), gtR(mT)
                'gridScaling(truth pattern) .* filtered', mn(kc .* obs), gtR(kc .* obs)
                'basinKernel b''x/b''b, EWH coeffs, no filter', (b' * xE) / (b' * b), NaN
                'basinKernel b''x/b''b, EWH coeffs, gauss300', (b' * xEf) / (b' * b), NaN
                'basinKernel b''x/b''b on STOKES coeffs', (b' * xS) / (b' * b), NaN
                };
            for r = 1:size(rows, 1)
                tc.log(1, sprintf('%-52s mean %9.6f  mass %10.4f Gt (%+.3f %%)', rows{r, 1}, ...
                    rows{r, 2}, rows{r, 3}, 100 * (rows{r, 3} / truthMass - 1)));
            end
            tc.log(1, sprintf(['leakageCorrect %d it (%s); none: %d it (%s); mass of the ' ...
                'leakage-corrected field with Re = 6371 km: %.4f Gt (%+.3f %%); ' ...
                'basinKernel area/exact %.5f; 1-deg mask area/exact %.5f'], ...
                iL.iterations, iL.stoppedBy, iT.iterations, iT.stoppedBy, gtRe(mL), ...
                100 * (gtRe(mL) / truthMass - 1), bi.areaFraction / ((1 - cosd(a)) / 2), ...
                sum(w(mask)) * deg2rad(1)^2 / (2 * pi * (1 - cosd(a)))));
            % physical bounds: the exact-mask inversion recovers the mean to
            % the 1-deg mask discretisation (0.2 % area, measured above)
            verifyEqual(tc, mn(mL), 1, 'RelTol', 5e-3);
            % the kernel route with the cap's own coefficients returns 1 up
            % to the quadrature-mask/true-cap mismatch (area ratio, logged)
            verifyEqual(tc, (b' * xE) / (b' * b), 1, 'RelTol', 5e-3);
        end

        function L_g5_gridScalingIsThePerPixelRegression(tc)
            % Oracle: k = sum_t true.*filt / sum_t filt.^2 per pixel, with
            % filt from an independently written analysis -> Gaussian ->
            % synthesis chain (same toolbox primitives, own loop), on a
            % model whose two patterns have DIFFERENT time behaviour so
            % every epoch matters. Also info.kMedian against the median of
            % k over the pixels whose model power passes MinSignal.
            % Tolerance 1e-10: identical primitives, summation order only.
            % Fault injection found that the shipped tests miss a 1e-6
            % scale on k, a dropped epoch and a non-accumulated denominator.
            lat = (-89:2:89)'; lon = (1:2:359)'; nmax = 44;
            [LO, LA] = meshgrid(lon, lat);
            p1 = double((sind(LA) * sind(10) + cosd(LA) * cosd(10) .* cosd(LO - 300)) >= cosd(15));
            p2 = exp(-((LA - 15).^2 + (LO - 330).^2) / 40);
            T = 7; model = zeros(numel(lat), numel(lon), T);
            for t = 1:T
                model(:, :, t) = p1 * sin(2 * pi * t / 7) + p2 * (0.3 + t / T);
            end
            [k, info] = shLowLevel.gridScaling(model, lat, lon, Filter = "gauss400", Nmax = nmax, Quiet = true);
            w = shLowLevel.shGaussianWeights(nmax, 400); w = w(:);
            num = 0; den = 0; sig = 0;
            for t = 1:T
                [C, S] = shLowLevel.shAnalysisGrid(model(:, :, t), lat, lon, nmax);
                f = shLowLevel.shSynthesis(C .* w, S .* w, 3.986004415e14, 6378136.3, lat, lon);
                num = num + model(:, :, t) .* f; den = den + f.^2; sig = sig + model(:, :, t).^2;
            end
            kk = nan(size(den)); st = den >= 1e-3 * max(den(:)); kk(st) = num(st) ./ den(st);
            on = isfinite(kk) & sig >= 1e-3 * max(sig(:));
            tc.log(1, sprintf('max|k - oracle| %.2e over %d pixels; kMedian %.12g vs %.12g', ...
                max(abs(k(st) - kk(st))), nnz(st), info.kMedian, median(kk(on))));
            verifyEqual(tc, isfinite(k), isfinite(kk));
            verifyEqual(tc, k(st), kk(st), 'AbsTol', 1e-10 * max(abs(kk(st))));
            verifyEqual(tc, info.kMedian, median(kk(on)), 'RelTol', 1e-10);
            verifyEqual(tc, info.onSignal, nnz(on));
        end

        % ============================================== claim probes
        function C_g5_effectiveCorrFalsePositiveRate(tc)
            % Claim (effectiveCorr help): ~6 % false positives at phi = 0.7
            % with the Bretherton (1999) Neff, ~30 % naive. Oracle: Monte
            % Carlo of independent AR(1) pairs, alpha = 0.05; tolerance =
            % claim + 3 binomial sigma (n = 2000: sigma = 0.0053).
            nMC = 2000; T = 120; fp = 0;
            for i = 1:nMC
                x = filter(1, [1 -0.7], randn(T, 1));
                y = filter(1, [1 -0.7], randn(T, 1));
                ec = shLowLevel.effectiveCorr(x, y);
                fp = fp + (ec.p < 0.05);
            end
            tc.log(1, sprintf('false-positive rate %.4f (n = %d, T = %d)', fp / nMC, nMC, T));
            verifyLessThan(tc, fp / nMC, 0.06 + 3 * 0.0053);
        end

        function C_g5_sensitivityKernelSolvesItsKKTSystem(tc)
            % Oracle: the bordered KKT system of min ||k-kE||_M^2 + a k'Nk
            % s.t. kE'k = kE'kE, solved independently by one dense solve.
            % Tolerance 1e-9 relative: two backslash solves of a system
            % with cond ~1e6 (measured below).
            idx = shLowLevel.shIndex(20, Nmin = 0);
            cap = @(la, lo) double(acosd(min(1, max(-1, sind(30) * sind(la) + ...
                cosd(30) * cosd(la) .* cosd(lo - 60)))) <= 12);
            sig = 1e-3 * (1 + (idx.n / 6).^2);
            for alpha = [1e-2 1 1e2]
                [k, info] = shLowLevel.sensitivityKernel(idx, cap, Alpha = alpha, Noise = sig);
                kE = info.kExact; M = diag(1 ./ (idx.n + 1)); N = diag(sig.^2);
                K = [M + alpha * N, -kE; kE', 0];
                sol = K \ [M * kE; kE' * kE];
                tc.log(1, sprintf('alpha %g: rel diff %.2e, gain-1 %.1e, cond %.1e', alpha, ...
                    norm(k - sol(1:end-1)) / norm(sol(1:end-1)), info.gain - 1, cond(K)));
                verifyEqual(tc, k, sol(1:end-1), 'AbsTol', 1e-9 * norm(sol(1:end-1)));
            end
        end

        function C_g5_slepianEigenvaluesAgainstTheExactCapKernel(tc)
            % Oracle: the exact concentration kernel of a polar cap (theta
            % = 30 deg, Lmax 12) block by order, K_nn'^m = c_m int_{cos30}^1
            % Pbar_nm Pbar_n'm dx (c_0 = 1/2, c_m = 1/4), by a 60-point
            % Gauss-Legendre rule on [cos30, 1] (exact for degree 24).
            % The toolbox evaluates the indicator on its quadrature grid, so
            % the boundary is quantised: the claim probed is the test's own
            % 2e-4 on lambda_1 at OverSample 8; default-OverSample errors
            % are logged for the accuracy table.
            L = 12; idx = shLowLevel.shIndex(L, Nmin = 0);
            [xg, wgt] = glNodes(60, cosd(30), 1);
            P = shLowLevel.legendreALF(L, asin(xg));
            lamEx = [];
            for m = 0:L
                nn = m:L;
                B = reshape(P(nn + 1, m + 1, :), numel(nn), []);
                Km = (B .* wgt.') * B.' * (0.5 * (m == 0) + 0.25 * (m > 0));
                e = eig((Km + Km') / 2);
                lamEx = [lamEx; e]; %#ok<AGROW>
                if m > 0, lamEx = [lamEx; e]; end %#ok<AGROW>
            end
            lamEx = sort(lamEx, 'descend');
            for os = [2 8]
                [~, ~, info] = shLowLevel.slepianBasis(idx, @(la, lo) double(la > 60), ...
                    NKeep = 3, OverSample = os);
                d = info.lamAll(1:12) - lamEx(1:12);
                tc.log(1, sprintf(['OverSample %d: max|lam - exact| over the top 12 = %.3e, ' ...
                    'Shannon %.4f vs exact %.4f, area/exact - 1 = %+.4f'], os, max(abs(d)), ...
                    info.shannon, sum(lamEx), info.areaFraction / ((1 - cosd(30)) / 2) - 1));
                if os == 8
                    verifyEqual(tc, info.lamAll(1), lamEx(1), 'AbsTol', 2e-4);
                end
            end
        end

        function C_g5_basinKernelCapAreaClaim(tc)
            % Claim (basinKernel help): ~18 % cap-area error at OverSample
            % 1 and ~5 % at 2, Lmax 20. Oracle: exact cap area fraction
            % (1 - cos 30)/2. Tolerance: the claim as an upper bound + 1 pt.
            idx = shLowLevel.shIndex(20, Nmin = 0);
            ex = (1 - cosd(30)) / 2;
            [~, i1] = shLowLevel.basinKernel(idx, @(la, lo) double(la > 60), OverSample = 1);
            [~, i2] = shLowLevel.basinKernel(idx, @(la, lo) double(la > 60), OverSample = 2);
            e1 = i1.areaFraction / ex - 1; e2 = i2.areaFraction / ex - 1;
            tc.log(1, sprintf('area error OverSample 1: %+.4f, 2: %+.4f', e1, e2));
            verifyLessThan(tc, abs(e1), 0.19);
            verifyLessThan(tc, abs(e2), 0.06);
        end

        function C_g5_gridScalingIsOneWithoutAFilter(tc)
            % Invariant: with Filter = "none" and a model band-limited below
            % Nmax the chain is the identity, so k = 1 wherever defined.
            % Tolerance 1e-9: analysis/synthesis round trip (8.7e-15 claim)
            % divided by small pixel power.
            lat = (-89:2:89)'; lon = (0:2:358)';
            C = zeros(16); S = C; C(3:16, 1:16) = tril(randn(14, 16), 2); S(3:16, 2:16) = tril(randn(14, 15), 1);
            model = zeros(numel(lat), numel(lon), 4);
            for t = 1:4
                model(:, :, t) = shLowLevel.shSynthesis(C * t + randn(16) .* tril(ones(16)) * 0.1, S, 1, 1, lat, lon);
            end
            k = shLowLevel.gridScaling(model, lat, lon, Filter = "none", Nmax = 40, Quiet = true);
            f = isfinite(k);
            tc.log(1, sprintf('finite %d of %d, max|k-1| %.2e', nnz(f), numel(k), max(abs(k(f) - 1))));
            verifyEqual(tc, k(f), ones(nnz(f), 1), 'AbsTol', 1e-9);
        end

        function C_g5_basinScalingIsTheLeastSquaresGain(tc)
            % Oracle: Landerer & Swenson (2012) gain k = argmin sum (T - k F)^2
            % = (F'T)/(F'F), solved here with lscov; sigma = sqrt(RSS/(n-1) /
            % F'F). Tolerance 1e-12 relative (one division each).
            idx = shLowLevel.shIndex(10);
            w = shLowLevel.shGaussianWeights(10, 500);
            W = diag(w(idx.n + 1));
            b = randn(idx.P, 1);
            T = 15; ep = 2005 + ((0:T-1)' + 0.5) / 12;
            Cs = zeros(11, 11, T); Ss = Cs;
            for t = 1:T
                Cs(3:11, :, t) = tril(randn(9, 11), 2); Ss(3:11, 2:11, t) = tril(randn(9, 10), 1);
            end
            ts = shSeries(Cs, Ss = Ss, Epochs = ep);
            [k, info] = shLowLevel.basinScaling(W, b, ts, Idx = idx, TYears = ep');
            F = zeros(T, 1); Tr = F;
            for t = 1:T
                x = shLowLevel.vecFromCS(Cs(:, :, t), Ss(:, :, t), idx);
                Tr(t) = b' * x / (b' * b); F(t) = b' * (W * x) / (b' * b);
            end
            [kk, se] = lscov(F, Tr);
            tc.log(1, sprintf('k %.15g vs %.15g; sigma %.6g vs %.6g', k, kk, info.sigmaK, se));
            verifyEqual(tc, k, kk, 'RelTol', 1e-12);
            verifyEqual(tc, info.sigmaK, se, 'RelTol', 1e-10);
        end

        function C_g5_taylorPointDistanceIsCenteredRMSD(tc)
            % Taylor (2001) law of cosines: distance of a plotted point to
            % the reference point = sqrt(s^2 + r^2 - 2 s r c). Tolerance
            % 1e-12 (trigonometric evaluation).
            f = figure('Visible', 'off'); cl = onCleanup(@() close(f));
            s = [0.8 1.3 0.5]; c = [0.9 0.5 0.99];
            shLowLevel.taylorDiagram(1.2, s, c);
            ln = findobj(gca, 'Type', 'line', 'Marker', 'o');
            x = flip([ln.XData]); y = flip([ln.YData]);
            d = hypot(x - 1.2, y); ex = sqrt(s.^2 + 1.44 - 2 * 1.2 * s .* c);
            tc.log(1, sprintf('max |d - crmsd| %.2e', max(abs(d - ex))));
            verifyEqual(tc, d, ex, 'AbsTol', 1e-12);
        end

        function C_g5_bprCompareHpaConversion(tc)
            % Claim: 1 hPa = 100/(rho g) m = 1.019716 cm (rho 1000, g
            % 9.80665). Oracle: a recorder equal to the grid in hPa gives
            % gain 1 and NSE 1. Tolerance 1e-12.
            T = 24; ep = 2005 + ((0:T-1)' + 0.5) / 12;
            g = 3 * sin(2 * pi * ep) + randn(T, 1);
            obp = struct('grid', reshape(repmat(g', 4, 1), 2, 2, T), 'lat', [10; 11], ...
                'lon', [359.5; 0.5], 'epochs', ep);
            st = struct('lat', 10.2, 'lon', 0.1, 'epochs', ep, 'value', g / (1e4 / (1000 * 9.80665)));
            rep = shLowLevel.bprCompare(obp, st);
            tc.log(1, sprintf('gain %.15g nse %.15g pixel [%g %g]', rep.gain, rep.nse, rep.pixel));
            verifyEqual(tc, rep.gain, 1, 'RelTol', 1e-12);
            verifyEqual(tc, rep.pixel, [10 0.5]);
        end

        function C_g5_compareSeriesPhaseLagAndAmplitude(tc)
            % Oracle: a C20 series and a copy delayed by 30 days with 0.8x
            % amplitude: phaseLagDays = +30, ampRatio = 0.8, trendDiff = 0.
            % Tolerance 0.05 d / 1e-6: exact sinusoids, the fit is exact.
            T = 48; ep = 2004 + ((0:T-1)' + 0.5) / 12;
            C1 = zeros(3, 3, T); C2 = C1;
            C1(3, 1, :) = 1e-10 * cos(2 * pi * (ep - 0.2));
            C2(3, 1, :) = 0.8e-10 * cos(2 * pi * (ep - 0.2 - 30 / 365.25));
            t1 = shSeries(C1, Ss = zeros(size(C1)), Epochs = ep);
            t2 = shSeries(C2, Ss = zeros(size(C2)), Epochs = ep);
            idx = shLowLevel.shIndex(2);
            b = double(idx.n == 2 & idx.m == 0 & idx.cs == 0);
            rep = shLowLevel.compareSeries({t1, t2}, Basin = b, Idx = idx);
            tc.log(1, sprintf('phaseLagDays %.4f ampRatio %.8f trendDiff %.3g', ...
                rep.phaseLagDays(2), rep.ampRatio(2), rep.trendDiff(2)));
            verifyEqual(tc, rep.phaseLagDays(2), 30, 'AbsTol', 0.05);
            verifyEqual(tc, rep.ampRatio(2), 0.8, 'RelTol', 1e-6);
        end

        function C_g5_oceanRMSErosionAndWeights(tc)
            % Oracle: ocean = southern hemisphere on a 1-deg cell-centre
            % grid; with 1000 km erosion (R = 6371 km) the kept rows are
            % those whose distance to lat 0.5 exceeds 1000 km: lat <= -8.5
            % (9.0 deg = 1000.8 km; -7.5 gives 889.6 km). A constant field
            % has RMS equal to the constant (summation rounding only).
            lat = (-89.5:1:89.5)'; lon = (0.5:1:359.5)';
            [r, info] = shLowLevel.oceanRMS(2.5 * ones(180, 360), lat, lon, @(la, lo) la < 0);
            keptRows = lat(any(info.mask, 2));
            tc.log(1, sprintf('rms %.15g, kept rows %g..%g', r, min(keptRows), max(keptRows)));
            verifyEqual(tc, r, 2.5, 'RelTol', 1e-13);   % ~3e4-term weighted sum
            verifyEqual(tc, max(keptRows), -8.5);
        end

        function C_g5_leakageDataDrivenDeviationRbarForm(tc)
            % Help: the deviation integral is computed with Rbar = F(R)
            % because "the filter is self-adjoint". Oracle: the direct form
            % avg(F(gbar R - gbarC)) for the Gaussian (self-adjoint; tolerance
            % 1e-4 relative: cos-weighted sum vs exact inner product). A DDK
            % is not self-adjoint; its difference is logged.
            lat = (-89:2:89)'; lon = (1:2:359)'; nmax = 44;
            [LO, LA] = meshgrid(lon, lat);
            mask = double((sind(LA) * sind(10) + cosd(LA) * cosd(10) .* cosd(LO - 300)) >= cosd(15));
            tt = 2005 + ((0:23)' + 0.5) / 12;
            G = zeros(numel(lat), numel(lon), 24);
            for k = 1:24
                G(:, :, k) = mask * sin(2 * pi * tt(k)) + 0.5 * cos(2 * pi * tt(k)) * ...
                    exp(-((LA - 10).^2 + (LO - 330).^2) / 50) + 0.2 * sind(LA * 3) .* cosd(LO);
            end
            filters = {"gauss400"};
            ddkF = fullfile(shLowLevel.dataFolder(Probe = true), 'DDK', 'Wbd_2-120.a_1d12p_4');
            if isfile(ddkF), filters{end+1} = shLowLevel.readDDK(ddkF, Nmax = nmax); end
            cellW = repmat(cosd(lat), 1, numel(lon)); area = sum(mask .* cellW, 'all');
            avg = @(f) sum(f .* mask .* cellW, 'all') / area;
            for f = 1:numel(filters)
                F = filters{f};
                Gf = G;
                for k = 1:24, Gf(:, :, k) = chain(G(:, :, k), lat, lon, nmax, F); end
                [~, inf1] = shLowLevel.leakageDataDriven(Gf, lat, lon, Mask = mask, Filter = F, Nmax = nmax);
                dD = zeros(24, 1);
                for k = 1:24
                    gb = Gf(:, :, k);
                    dD(k) = avg(chain(gb .* mask - avg(gb), lat, lon, nmax, F));
                end
                rel = norm(inf1.deviationOnce - dD) / norm(dD);
                tc.log(1, sprintf('filter %d: Rbar form vs direct, rel diff %.3e', f, rel));
                if f == 1, verifyLessThan(tc, rel, 1e-4); end
            end
        end
    end
end

% ------------------------------------------------------------- helpers
function tf = capTest(la, lo, a)
tf = (sind(la) * sind(50) + cosd(la) * cosd(50) .* cosd(lo - 20)) >= cosd(a);
end

function [lat, lon, truth, obs, mask, nmax, Cs, Ss, kn] = capFixture(radiusKm)
% 1 m EWH cap, radius 6 deg at (50N, 20E), nmax 60, oracle coefficients,
% observed = Gaussian-filtered synthesis on a 1-deg cell-centre grid
R = 6378136.3; GM = 3.986004415e14; nmax = 60; a = 6;
kn = readmatrix(fullfile(shLowLevel.testDataDir(), 'loadLoveNumbers_Gegout97.txt'), ...
    FileType = 'text', NumHeaderLines = 2);
kn = kn(1:nmax + 1, 1);
[Cs, Ss] = capStokes(nmax, a, 50, 20, kn, R, 5517, 1000);
lat = (-89.5:1:89.5)'; lon = (0.5:1:359.5)';
[LO, LA] = meshgrid(lon, lat);
mask = capTest(LA, LO, a);
truth = double(mask);
wg = shLowLevel.shGaussianWeights(nmax, radiusKm); wg = wg(:);
obs = shLowLevel.shSynthesis(Cs .* wg, Ss .* wg, GM, R, lat, lon, 'Quantity', 'ewh', 'kn', kn, 'Nmin', 0);
end

function [C, S] = capStokes(nmax, alpha, lat0, lon0, kn, R, rhoA, rhoW)
% closed form: indicator of a cap of radius alpha, Legendre coefficients
% a_0 = (1-x)/2, a_n = (P_(n-1)(x) - P_(n+1)(x))/2, x = cos(alpha); rotated
% to (lat0, lon0) by the addition theorem; EWH -> Stokes by
% 3 rho_w (1 + k_n) / (R rho_ave (2n+1)) (Wahr et al. 1998, eq. 14)
x = cosd(alpha);
Pn = zeros(nmax + 2, 1); Pn(1) = 1; Pn(2) = x;
for n = 1:nmax
    Pn(n + 2) = ((2 * n + 1) * x * Pn(n + 1) - n * Pn(n)) / (n + 1);
end
an = zeros(nmax + 1, 1); an(1) = (1 - x) / 2;
for n = 1:nmax
    an(n + 1) = (Pn(n) - Pn(n + 2)) / 2;
end
P0 = shLowLevel.legendreALF(nmax, deg2rad(lat0));
C = zeros(nmax + 1); S = C;
for n = 0:nmax
    for m = 0:n
        e = an(n + 1) / (2 * n + 1) * P0(n + 1, m + 1);
        C(n + 1, m + 1) = e * cosd(m * lon0); S(n + 1, m + 1) = e * sind(m * lon0);
    end
    f = 3 * rhoW * (1 + kn(n + 1)) / (R * rhoA * (2 * n + 1));
    C(n + 1, :) = C(n + 1, :) * f; S(n + 1, :) = S(n + 1, :) * f;
end
end

function [x, w] = glNodes(n, a, b)
% Golub-Welsch Gauss-Legendre nodes/weights on [a, b] (independent of
% shLowLevel.gaussLegendre)
k = 1:n-1; beta = k ./ sqrt(4 * k.^2 - 1);
[V, D] = eig(diag(beta, 1) + diag(beta, -1));
t = diag(D); w = 2 * V(1, :)'.^2;
x = (b - a) / 2 * t + (a + b) / 2; w = w * (b - a) / 2;
end

function out = chain(field, lat, lon, nmax, F)
[C, S] = shLowLevel.shAnalysisGrid(field, lat, lon, nmax);
if isstruct(F)
    [C, S] = shLowLevel.applyDDK(C, S, F);
else
    w = shLowLevel.shGaussianWeights(nmax, 400); C = C .* w(:); S = S .* w(:);
end
out = shLowLevel.shSynthesis(C, S, 3.986004415e14, 6378136.3, lat, lon);
end
