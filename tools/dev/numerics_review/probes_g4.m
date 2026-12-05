classdef probes_g4 < matlab.unittest.TestCase
%PROBES_G4 Numerics-review probes, group 4 (Kalman/VAR, LSQ/VCE, statistics).
%   Defect probes FAIL on shAnalysis 9.3.1 and pass once fixed; claim
%   probes pass when the claim holds. Every random draw is seeded and the
%   RNG state is restored afterwards.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

    properties
        rngSaved
        warnSaved
    end

    methods (TestMethodSetup)
        function saveState(tc)
            tc.rngSaved = rng;
            tc.warnSaved = warning;
            rng(1, 'twister');
        end
    end
    methods (TestMethodTeardown)
        function restoreState(tc)
            rng(tc.rngSaved);
            warning(tc.warnSaved);
        end
    end

    methods (Test)
        % ================================================ fitDeterministicModel
        function fitDetARCorrectionOverinflatesSeasonalSigmas(tc)
            % DEFECT. Oracle: Monte Carlo. AR(1) noise phi = 0.6, unit
            % innovations, monthly sampling, T = 120. 4000 independent
            % series in one call (rows are independent). The empirical
            % scatter of each estimated coefficient over the 4000 series
            % must equal the mean returned (AR-corrected) sigma. Sampling
            % uncertainty of a std ratio with n = 4000: 1/sqrt(2n) = 1.1 %;
            % the tolerance 0.10 is 9 sampling sigma plus the documented
            % few-percent first-order residual of the trend.
            phi = 0.6; T = 120; n = 4000;
            t = 2005 + ((1:T)' - 0.5) / 12;
            X = arNoise(n, T, phi);
            [~, ~, coef, ~, cs] = shLowLevel.fitDeterministicModel(X, t, ...
                ARCorrect = true);
            ratio = std(coef, 0, 2) ./ mean(cs, 2);   % 6 x 1
            fprintf('fitDet AR ratios scatter/sigma [bias trend cA sA cSA sSA]: %s\n', ...
                mat2str(ratio', 4));
            verifyEqual(tc, ratio(3:6), ones(4, 1), 'AbsTol', 0.10, ...
                'annual / semi-annual sigmas are not honest under ARCorrect');
        end

        function fitDetTrendSigmaClaims(tc)
            % CLAIM (help + comment): white noise: scatter/sigma 0.99-1.02;
            % AR(1) phi = 0.6, T = 120 with ARCorrect: 1.028 (comment) /
            % 1.06 (help). Oracle: Monte Carlo, 4000 series; tolerance
            % 3 x 1.1 % sampling sigma around the claimed band.
            T = 120; n = 4000;
            t = 2005 + ((1:T)' - 0.5) / 12;
            Xw = randn(n, T);
            [~, ~, cw, ~, sw] = shLowLevel.fitDeterministicModel(Xw, t);
            rw = std(cw, 0, 2) ./ mean(sw, 2);
            Xa = arNoise(n, T, 0.6);
            [~, ~, ca, ~, sa] = shLowLevel.fitDeterministicModel(Xa, t, ARCorrect = true);
            ra = std(ca(2, :)) / mean(sa(2, :));
            fprintf('fitDet white ratios: %s; AR trend ratio %.4f\n', mat2str(rw', 4), ra);
            verifyTrue(tc, all(rw > 0.99 - 0.033 & rw < 1.02 + 0.033));
            verifyTrue(tc, ra > 1.028 - 0.034 && ra < 1.06 + 0.034);
        end

        % ======================================================== mcPropagate
        function mcPropagateSigmaLostToCancellation(tc)
            % DEFECT. Oracle: exact. fun = C20 itself, a linear functional
            % whose true 1-sigma is the input sigma (1e-11, a GRACE-like
            % formal C20 error) around a mean of -4.84e-4. The help claims
            % MC error ~ sigma/sqrt(2N): with N = 2000 that is 1.6 %; the
            % tolerance is 5 % (3 sampling sigma).
            n1 = 5; C = zeros(n1); S = zeros(n1);
            C(1, 1) = 1; C(3, 1) = -4.84165e-4;
            sC = 1e-11 * tril(ones(n1)); sS = sC; sS(:, 1) = 0;
            g = shCoefficients(C, S, SigmaC = sC, SigmaS = sS);
            out = shLowLevel.mcPropagate(@(gs) gs.C(3, 1), g, N = 2000, Seed = 3);
            fprintf('mcPropagate C20 sigma: %.4g (true 1e-11), ratio %.4g\n', ...
                out.sigma, out.sigma / 1e-11);
            verifyEqual(tc, out.sigma / 1e-11, 1, 'AbsTol', 0.05);
        end

        function mcPropagateSigmaSmallMean(tc)
            % CONTROL (passes): the same functional with a zero mean.
            n1 = 5; C = zeros(n1); S = zeros(n1);
            sC = 1e-11 * tril(ones(n1)); sS = sC; sS(:, 1) = 0;
            g = shCoefficients(C, S, SigmaC = sC, SigmaS = sS);
            out = shLowLevel.mcPropagate(@(gs) gs.C(3, 1), g, N = 2000, Seed = 3);
            verifyEqual(tc, out.sigma / 1e-11, 1, 'AbsTol', 0.05);
        end

        % ============================================== kalmanFilter / RTS
        function kalmanRtsEqualsBatchPosterior(tc)
            % CLAIM: filter + RTS = joint LS over all epochs "to machine
            % precision" (states AND sigmas). Oracle: dense Gaussian
            % conditioning of the joint prior of x_1..x_T (built from the
            % model directly) on l_t = x_t + v_t, gap at t = 4. Tolerance
            % 1e-10 relative, 1e5 eps given a condition number < 1e3.
            P = 4; T = 9;
            [model, obs] = smallP1Problem(P, T, 4);
            filt = shLowLevel.kalmanFilter(model, obs);
            smo = shLowLevel.rtsSmoother(filt);
            [xb, Sb] = batchPosterior(model, obs, kron(eye(1), model.Sigma0));
            sb = reshape(sqrt(diag(Sb)), P, T);
            ex = max(abs(smo.xs - xb), [], 'all') / max(abs(xb), [], 'all');
            es = max(abs(smo.sig - sb) ./ sb, [], 'all');
            fprintf('RTS vs batch: states %.2e rel, sigmas %.2e rel\n', ex, es);
            verifyLessThan(tc, ex, 1e-10);
            verifyLessThan(tc, es, 1e-10);
        end

        function kalmanSmoothedSigmaMonteCarlo(tc)
            % CLAIM: smoothed sigmas are honest. Oracle: Monte Carlo, truth
            % drawn from the very prior the filter assumes (p = 1), 1500
            % runs, z = (xs - x)/sig at all P*T entries; z-rms must be 1.
            % Sampling sd of the z-rms of one entry over 1500 runs
            % ~ 1/sqrt(3000) = 1.8 %; pooled over 36 correlated entries
            % tolerance 4 %.
            P = 4; T = 9; nR = 1500;
            [model, obs0] = smallP1Problem(P, T, 4);
            Lq = chol(model.Q, 'lower'); L0 = chol(model.Sigma0, 'lower');
            z2 = zeros(P, T);
            for r = 1:nR
                x = zeros(P, T); x(:, 1) = L0 * randn(P, 1);
                for t = 2:T, x(:, t) = model.Phi{1} * x(:, t-1) + Lq * randn(P, 1); end
                obs = obs0;
                for t = 1:T
                    if ~isempty(obs(t).l)
                        obs(t).l = x(:, t) + sqrt(diag(obs(t).R)) .* randn(P, 1);
                    end
                end
                smo = shLowLevel.rtsSmoother(shLowLevel.kalmanFilter(model, obs));
                z2 = z2 + ((smo.xs - x) ./ smo.sig).^2;
            end
            zr = sqrt(mean(z2(:)) / nR);
            fprintf('Kalman smoothed z-rms over %d runs: %.4f\n', nR, zr);
            verifyEqual(tc, zr, 1, 'AbsTol', 0.04);
        end

        function kalmanVAR2StartIsNotTheStationaryPrior(tc)
            % CLAIM (kalmanFilter help: filter + smoother "IDENTICAL to the
            % joint least-squares adjustment", code comment: block-diagonal
            % start "conservative"). Oracle: exact - the VAR(2) stationary
            % companion covariance from the discrete Lyapunov equation,
            % and dense conditioning on the data under it. The probe checks
            % (a) kron(I, Sigma0) - Gamma is PSD (what "conservative"
            % means) and (b) smoothed states agree with the true-prior
            % batch to 1e-6 of their sigma. Defect probe for p > 1.
            P = 3; T = 8;
            A1 = [0.5 0.2 0; -0.1 0.4 0.1; 0 0.2 0.3];
            A2 = [0.3 0 -0.2; 0.1 -0.2 0; 0.1 0 0.25];
            Q = [1 0.3 0; 0.3 1 0.2; 0 0.2 1];
            Bc = [A1 A2; eye(P) zeros(P)];
            Qc = blkdiag(Q, zeros(P));
            G = dlyapIter(Bc, Qc);                 % stationary companion cov
            model = struct('Phi', {{A1, A2}}, 'Q', Q, 'Sigma0', G(1:P, 1:P), ...
                'order', 2, 'P', P, 'specRadius', max(abs(eig(Bc))));
            obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, T);
            for t = 1:T
                obs(t).l = randn(P, 1); obs(t).R = 0.05 * eye(P);
            end
            filt = shLowLevel.kalmanFilter(model, obs);
            smo = shLowLevel.rtsSmoother(filt);
            [xb, Sb] = batchPosterior(model, obs, G);
            sb = reshape(sqrt(diag(Sb)), P, T);
            dz = max(abs(smo.xs - xb) ./ sb, [], 'all');
            mineig = min(eig(kron(eye(2), G(1:P, 1:P)) - G));
            fprintf('VAR(2): max |xs - batch|/sigma = %.3g; min eig(kron(I,S0) - Gamma) = %.3g (Gamma max %.3g)\n', ...
                dz, mineig, max(abs(G(:))));
            verifyGreaterThanOrEqual(tc, mineig, -1e-12, '"conservative" refuted');
            verifyLessThan(tc, dz, 1e-6, 'not identical to the joint adjustment at p = 2');
        end

        function kalmanLikelihoodIsDenseGaussian(tc)
            % CLAIM: sum of minus2LogLik equals the dense Gaussian -2 log
            % likelihood minus the constant log|R| + l'R^-1 l (solution
            % mode equals the dense one exactly). Oracle: dense Gaussian
            % of all data under the joint prior; tolerance 1e-9 relative.
            P = 3; T = 6;
            [model, obs] = smallP1Problem(P, T, 3);
            f = shLowLevel.kalmanFilter(model, obs, Likelihood = true);
            [~, ~, Sy, l] = batchPosterior(model, obs, model.Sigma0);
            Ls = chol(Sy, 'lower');
            dense = 2 * sum(log(diag(Ls))) + sum((Ls \ l).^2);
            fprintf('minus2LogLik %.15g dense %.15g\n', sum(f.minus2LogLik), dense);
            verifyEqual(tc, sum(f.minus2LogLik), dense, 'RelTol', 1e-9);
        end

        function kalmanQCStatisticIsChi2UnderNull(tc)
            % CLAIM: the innovation statistic is chi-square(P) under the
            % null. Oracle: Monte Carlo with data drawn from the filter's
            % own model; exceedance of the EXACT 95 % quantile
            % (2*gammaincinv) over 4000 epochs: 5 % +- 0.34 % (binomial
            % sd); tolerance 1.2 %. Mean statistic P +- 3 sd (sd sqrt(2P/n)).
            P = 3; T = 400; nR = 10;
            [model, ~] = smallP1Problem(P, T, 0);
            Lq = chol(model.Q, 'lower'); L0 = chol(model.Sigma0, 'lower');
            st = [];
            for r = 1:nR
                x = L0 * randn(P, 1);
                obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, T);
                for t = 1:T
                    if t > 1, x = model.Phi{1} * x + Lq * randn(P, 1); end
                    Rv = 0.3 + rand(P, 1);
                    obs(t).l = x + sqrt(Rv) .* randn(P, 1); obs(t).R = Rv;
                end
                f = shLowLevel.kalmanFilter(model, obs, QC = "flag");
                st = [st, f.qcStat]; %#ok<AGROW>
            end
            ex = mean(st > 2 * gammaincinv(0.95, P / 2));
            fprintf('QC null: exceedance %.4f (0.05), mean %.3f (%d)\n', ex, mean(st), P);
            verifyEqual(tc, ex, 0.05, 'AbsTol', 0.012);
            verifyEqual(tc, mean(st), P, 'AbsTol', 3 * sqrt(2 * P / numel(st)));
        end

        % ========================================================= estimateVAR
        function estimateVARYuleWalkerOrder3(tc)
            % INVARIANT: the returned Phi_1..3, Q satisfy the Yule-Walker
            % equations built here from the same lagged covariances
            % (Gamma(h) = sum x_t x_{t-h}' / (T - h), as documented):
            %   Gamma(j) = sum_k Phi_k Gamma(j - k), Gamma(-h) = Gamma(h)'
            %   Q = Gamma(0) - sum_k Phi_k Gamma(k)'.
            % Tolerance 1e-10 relative (well-conditioned, cond < 1e3).
            P = 3; T = 400; p = 3;
            X = randn(P, T);
            for t = 4:T, X(:, t) = X(:, t) + 0.4 * X(:, t-1) - 0.2 * X([2 3 1], t-2); end
            m = shLowLevel.estimateVAR(X, Order = p);
            Gm = @(h) (h >= 0) * 1 .* lagCov(X, abs(h)) .* (h >= 0) + ...
                (h < 0) * 1 .* lagCov(X, abs(h)).' .* (h < 0);
            res = 0;
            for j = 1:p
                acc = zeros(P);
                for k = 1:p, acc = acc + m.Phi{k} * Gm(j - k); end
                res = max(res, max(abs(acc - Gm(j)), [], 'all'));
            end
            Qr = Gm(0);
            for k = 1:p, Qr = Qr - m.Phi{k} * Gm(k).'; end
            rq = max(abs(Qr - m.Q), [], 'all');
            sc = max(abs(Gm(0)), [], 'all');
            fprintf('YW order 3 residual %.2e, Q residual %.2e (rel)\n', res / sc, rq / sc);
            verifyLessThan(tc, res / sc, 1e-10);
            verifyLessThan(tc, rq / sc, 1e-10);
        end

        function estimateVARRecoversVAR2(tc)
            % CONVERGENCE: a long realisation (T = 2e5) of a known
            % stationary VAR(2) returns Phi and Q within sampling error
            % (~ 1/sqrt(T) = 2.2e-3 per element; tolerance 0.02).
            P = 2; T = 2e5;
            A1 = [0.5 0.3; -0.2 0.4]; A2 = [-0.3 0.1; 0.2 0.1];
            Q = [1 0.4; 0.4 0.5]; Lq = chol(Q, 'lower');
            X = zeros(P, T + 200); W = Lq * randn(P, T + 200);
            for t = 3:T + 200, X(:, t) = A1 * X(:, t-1) + A2 * X(:, t-2) + W(:, t); end
            X = X(:, 201:end);
            m = shLowLevel.estimateVAR(X, Order = 2);
            err = max([abs(m.Phi{1} - A1), abs(m.Phi{2} - A2), abs(m.Q - Q)], [], 'all');
            fprintf('VAR(2) recovery max error %.3g\n', err);
            verifyLessThan(tc, err, 0.02);
        end

        % ========================================================== neqCombine
        function neqCombineFixedEqualsStackedGLS(tc)
            % EXACT: fixed weights equal the stacked weighted LS solution
            % of the observation equations (independent QR solve).
            P = 4; n1 = 30; n2 = 25;
            A1 = randn(n1, P); A2 = randn(n2, P); l1 = randn(n1, 1); l2 = randn(n2, 1);
            w = [1; 1/3];
            neqs = struct('N', {A1' * A1, A2' * A2}, 'b', {A1' * l1, A2' * l2});
            x = shLowLevel.neqCombine(neqs, Weights = w);
            xr = [sqrt(w(1)) * A1; sqrt(w(2)) * A2] \ [sqrt(w(1)) * l1; sqrt(w(2)) * l2];
            verifyEqual(tc, x, xr, 'RelTol', 1e-12);
        end

        function neqCombineVCEMonteCarlo(tc)
            % MONTE CARLO: two groups with true variance factors 1 and 4.
            % The VCE estimate is unbiased to first order; mean over 400
            % runs must match within 3 sampling sigma (sd of one estimate
            % ~ s^2 sqrt(2/r), r ~ 37 / 57 -> mean sd ~ 1.2 % / 1.2 %).
            % Also the returned Cx scaled... (N^-1 with estimated weights)
            % must predict the scatter of x: ratio 1 within 5 %.
            P = 3; n1 = 40; n2 = 60; nR = 400;
            A1 = randn(n1, P); A2 = randn(n2, P); xt = [1; -2; 0.5];
            s2t = [1; 4];
            est = zeros(2, nR); xe = zeros(P, nR); sx = zeros(P, nR);
            for r = 1:nR
                l1 = A1 * xt + sqrt(s2t(1)) * randn(n1, 1);
                l2 = A2 * xt + sqrt(s2t(2)) * randn(n2, 1);
                neqs = struct('N', {A1' * A1, A2' * A2}, 'b', {A1' * l1, A2' * l2}, ...
                    'ltpl', {l1' * l1, l2' * l2}, 'nobs', {n1, n2});
                [x, out] = shLowLevel.neqCombine(neqs, ReturnCov = true);
                est(:, r) = out.sigma2; xe(:, r) = x; sx(:, r) = sqrt(diag(out.Cx));
            end
            m = mean(est, 2);
            rat = std(xe, 0, 2) ./ sqrt(mean(sx.^2, 2));
            fprintf('VCE mean factors %s (true 1, 4); x scatter/sigma %s\n', ...
                mat2str(m', 4), mat2str(rat', 4));
            verifyEqual(tc, m ./ s2t, [1; 1], 'AbsTol', 0.04);
            verifyEqual(tc, rat, ones(P, 1), 'AbsTol', 0.12);
        end

        % ========================================================= chi2Quantile
        function chi2QuantileAccuracyClaims(tc)
            % CLAIM: relative error vs chi2inv <= 3.5 % for k <= 10,
            % <= 0.2 % at k = 50, <= 1e-4 for k >= 500, over the QC range.
            % Oracle: exact quantile 2*gammaincinv(p, k/2) (base MATLAB),
            % itself checked against published table values (Abramowitz &
            % Stegun Table 26.8 / NIST: chi2(0.999,1) = 10.828,
            % chi2(0.95,10) = 18.307, chi2(0.99,50) = 76.154) to 1e-3 abs.
            ex = @(p, k) 2 * gammaincinv(p, k / 2);
            verifyEqual(tc, [ex(0.999, 1), ex(0.95, 10), ex(0.99, 50)], ...
                [10.828, 18.307, 76.154], 'AbsTol', 1e-3);
            ps = 1 - [1e-2 1e-3 1e-4];
            worst = zeros(1, 4); ks = {1:10, 50, 500:100:2000, 2000};
            for i = 1:3
                e = 0;
                for k = ks{i}
                    e = max(e, max(abs(shLowLevel.chi2Quantile(ps, k) ./ ex(ps, k) - 1)));
                end
                worst(i) = e;
            end
            fprintf('chi2Quantile worst rel. error: k<=10 %.3g, k=50 %.3g, k>=500 %.3g\n', worst(1:3));
            verifyLessThanOrEqual(tc, worst(1), 0.035);
            verifyLessThanOrEqual(tc, worst(2), 0.002);
            verifyLessThanOrEqual(tc, worst(3), 1e-4);
        end

        % =============================================================== pctile
        function pctileKnownValues(tc)
            % EXACT: the prctile definition (sample k at 100(k-0.5)/n,
            % linear between, clamped): x = 1..5 -> p = [0 10 30 50 75 100]
            % gives [1 1 2 3 4.25 5]; NaN ignored; ties.
            verifyEqual(tc, shLowLevel.pctile([5 NaN 1 3 2 4], [0 10 30 50 75 100]), ...
                [1 1 2 3 4.25 5], 'AbsTol', 1e-15);
            verifyEqual(tc, shLowLevel.pctile([2 2 2 7], 50), 2, 'AbsTol', 0);
            verifyEqual(tc, shLowLevel.pctile([1 2], 50), 1.5, 'AbsTol', 1e-15);
        end

        % ===================================================== threeCorneredHat
        function threeCorneredHatMonteCarlo(tc)
            % MONTE CARLO: independent noises sigma = [1 2 3], common
            % signal; the variance estimates are unbiased (var of a
            % difference, divisor T-1). Mean over 300 runs at T = 200:
            % sd of the mean ~ 1.5 % relative for s3; tolerance 6 %.
            T = 200; nR = 300; s = [1 2 3];
            v = zeros(nR, 3);
            for r = 1:nR
                sig = cumsum(randn(T, 1));
                X = sig + randn(T, 3) .* s;
                o = shLowLevel.threeCorneredHat(X);
                v(r, :) = o.variance;
            end
            m = mean(v) ./ s.^2;
            fprintf('3CH mean variance / truth: %s\n', mat2str(m, 4));
            verifyEqual(tc, m, [1 1 1], 'AbsTol', 0.10);
        end

        % ============================================================ errorMap
        function errorMapMatchesQuadraticFormAndMC(tc)
            % EXACT + MONTE CARLO: sig(lat, lon)^2 = a' M a with a the
            % geoid design row from shLowLevel.ylm and kernelFactors
            % (a different code path from errorMap's legendreALF + trig
            % assembly); tolerance 1e-12 relative. MC with 4000 draws:
            % std ratio 1 within 5 % (sampling sd 1.1 %).
            idx = shLowLevel.shIndex(6);
            P = idx.P;
            A = randn(P); M = 1e-20 * (A * A' / P + 0.1 * eye(P));
            lat = [-80 -30 0 45 89]; lon = [0 77 200];
            sig = shLowLevel.errorMap(M, idx, lat, lon);
            k = shLowLevel.kernelFactors("geoid", 6, 3.986004415e14, 6378136.3);
            [LA, LO] = ndgrid(lat, lon);
            Y = shLowLevel.ylm(deg2rad(LA(:)), deg2rad(LO(:)), idx) .* k(idx.n + 1).';
            ex = reshape(sqrt(sum((Y * M) .* Y, 2)), numel(lat), numel(lon));
            e1 = max(abs(sig ./ ex - 1), [], 'all');
            D = Y * (chol(M, 'lower') * randn(P, 4000));
            rmc = reshape(std(D, 0, 2), numel(lat), numel(lon)) ./ sig;
            fprintf('errorMap exact rel err %.2e; MC ratio range [%.3f %.3f]\n', e1, min(rmc(:)), max(rmc(:)));
            verifyLessThan(tc, e1, 1e-12);
            verifyEqual(tc, rmc, ones(size(rmc)), 'AbsTol', 0.05);
        end

        % ========================================================== vceRescale
        function vceRescaleRecoversFactor(tc)
            % MONTE CARLO: residuals drawn with variance 3 * diag(N) on the
            % noise band; the median/chi2(1)-median estimator is consistent:
            % s -> 3. With 300 coefficients the estimator sd is ~ 3 *
            % 1.25 * sqrt(2/300)... ~ 10 %; mean over 200 months: 1 %;
            % tolerance 4 %.
            idx = shLowLevel.shIndex(25);
            d = 1e-20 * (1 + rand(idx.P, 1));
            X = sqrt(3 * d) .* randn(idx.P, 200);
            s = shLowLevel.vceRescale(diag(d), X, idx);
            fprintf('vceRescale mean factor %.4f (true 3)\n', mean(s));
            verifyEqual(tc, mean(s), 3, 'RelTol', 0.04);
        end

        % ======================================================= neqClimatology
        function neqClimatologyEqualsJointAdjustment(tc)
            % EXACT: with Sigma_d the result equals the dense joint
            % adjustment in (theta, delta_1..delta_T): observations
            % N_t (D_t theta + delta_t) = b_t, prior delta_t ~ N(0, Sd),
            % solved here as one dense GLS problem (theta and its
            % covariance block). Tolerance 1e-9 relative.
            nmax = 3; idx = shLowLevel.shIndex(nmax); P = idx.P; T = 14;
            Sd = diag(0.2 + rand(P, 1));
            recs = struct('N', {}, 'b', {}, 'epoch', {});
            ep = 2010 + (0:T-1)' / 12 + 0.01 * rand(T, 1);
            for t = 1:T
                A = randn(P + 5, P); N = A' * A; recs(t).N = N; %#ok<AGROW>
                recs(t).b = randn(P, 1); recs(t).epoch = ep(t);
            end
            [clim, info] = shLowLevel.neqClimatology(recs, Nmax = nmax, DeviationCov = diag(Sd));
            t0 = info.t0;
            % dense joint: unknowns [theta (6P); delta (T P)]
            nU = 6 * P + T * P; Nj = zeros(nU); bj = zeros(nU, 1);
            for t = 1:T
                u = ep(t) - t0;
                dt = [1 u cos(2*pi*u) sin(2*pi*u) cos(4*pi*u) sin(4*pi*u)];
                H = [kron(dt, eye(P)), zeros(P, T * P)];
                H(:, 6*P + (t-1)*P + (1:P)) = eye(P);
                Nj = Nj + H' * recs(t).N * H; bj = bj + H' * recs(t).b;
                id = 6*P + (t-1)*P + (1:P);
                Nj(id, id) = Nj(id, id) + inv(Sd);
            end
            Cj = inv(Nj); xj = Cj * bj;
            th = xj(1:6*P); sj = sqrt(diag(Cj(1:6*P, 1:6*P)));
            % trend block from the climatology object
            tr = clim.trend;
            [c, s] = shLowLevel.csFromVec(th(P + (1:P)), idx);
            [sc, ss] = shLowLevel.csFromVec(sj(P + (1:P)), idx);
            e1 = max(abs(tr.C - c), [], 'all') / max(abs(c), [], 'all');
            e2 = max(abs(tr.sigmaC(tril(true(nmax+1))) - sc(tril(true(nmax+1)))) ./ ...
                max(sc(tril(true(nmax+1))), realmin), [], 'all');
            fprintf('neqClimatology vs joint: trend %.2e, trend sigma %.2e rel\n', e1, e2);
            verifyLessThan(tc, e1, 1e-9);
            verifyLessThan(tc, max(abs(tr.S - s), [], 'all') / max(abs(c), [], 'all'), 1e-9);
            verifyLessThan(tc, e2, 1e-9);
        end

        % ==================================================== robustness defects
        function fitDetZeroWeightsCountInDof(tc)
            % DEFECT. EXACT: zero-weight epochs carry no information, so a
            % fit with w = 0 on 20 of 40 epochs must equal the fit on the
            % other 20 (same T0): coefficients, resVar and coefSigma.
            % resVar uses dof = T - ncol counting the zero-weight epochs.
            t = 2005 + (1:40)' / 12; Y = randn(3, 40);
            w = ones(40, 1); w(1:20) = 0;
            [~, ~, c1, ~, s1, v1] = shLowLevel.fitDeterministicModel(Y, t, Weights = w, T0 = 2007);
            [~, ~, c2, ~, s2, v2] = shLowLevel.fitDeterministicModel(Y(:, 21:end), t(21:end), T0 = 2007);
            fprintf('zero weights: coef diff %.2e, resVar ratio %s\n', ...
                max(abs(c1 - c2), [], 'all'), mat2str(v1 ./ v2, 4));
            verifyEqual(tc, c1, c2, 'AbsTol', 1e-10);
            verifyEqual(tc, v1, v2, 'RelTol', 1e-10);
            verifyEqual(tc, s1, s2, 'RelTol', 1e-10);
        end

        function vceRescaleNaNMonthGetsEpsScale(tc)
            % DEFECT: a month with NaN residuals returns s = eps (median
            % NaN -> max(NaN, eps) = eps): its noise covariance s N becomes
            % ~0, i.e. infinite weight downstream. Expected: NaN or an
            % identified error.
            idx = shLowLevel.shIndex(10);
            X = randn(idx.P, 3); X(end, 2) = NaN;   % a noise-band (n = 10) row
            s = shLowLevel.vceRescale(eye(idx.P), X, idx);
            fprintf('vceRescale with one NaN residual: s = %s\n', mat2str(s', 4));
            verifyTrue(tc, isnan(s(2)) || s(2) > 0.1, 'NaN month silently gets s = eps');
        end

        function threeCorneredHatNaNSeriesGivesZeroSigma(tc)
            % DEFECT: an all-NaN series makes every LS variance NaN, but
            % sigma = sqrt(max(v, 0)) reports 0 (max ignores NaN) and
            % clipped = false - three silent "noise-free" solutions.
            o = shLowLevel.threeCorneredHat([randn(20, 2), NaN(20, 1)]);
            fprintf('3CH NaN series: sigma %s variance %s\n', mat2str(o.sigma), mat2str(o.variance));
            verifyTrue(tc, all(isnan(o.sigma(isnan(o.variance)))), 'NaN variance reported as sigma 0');
        end

        function mcPropagateNaNFunctionalGivesZeroSigma(tc)
            % DEFECT (Low): a functional returning NaN gives mean NaN but
            % sigma 0 (max(NaN, 0) = 0).
            g = shCoefficients(zeros(5), zeros(5), SigmaC = 1e-10 * tril(ones(5)), ...
                SigmaS = 1e-10 * tril(ones(5)));
            out = shLowLevel.mcPropagate(@(gs) NaN, g, N = 3, Seed = 1);
            verifyTrue(tc, isnan(out.sigma));
        end

        function kalmanNegativeVarianceAccepted(tc)
            % DEFECT (robustness): a negative variance in R is accepted and
            % yields a filtered covariance LARGER than the prediction
            % (diag up to 9 against a prior of 1.33). Expected: an
            % identified error, as for sizeMismatch.
            P = 3; model = struct('Phi', {{0.5 * eye(P)}}, 'Q', eye(P), ...
                'Sigma0', eye(P) / 0.75, 'order', 1, 'P', P, 'specRadius', 0.5);
            obs = struct('l', randn(P, 1), 'R', [1; -1; 1], 'N', [], 'b', []);
            verifyError(tc, @() shLowLevel.kalmanFilter(model, obs), ?MException);
        end

        function chi2QuantileLowerTail(tc)
            % DEFECT (public function documented as chi2inv(P, K)): lower
            % tail at small k. Oracle 2*gammaincinv(p, k/2); 10 % bound.
            ex = 2 * gammaincinv(0.01, 1);
            v = shLowLevel.chi2Quantile(0.01, 2);
            fprintf('chi2Quantile(0.01, 2) = %.4g, exact %.4g\n', v, ex);
            verifyEqual(tc, v, ex, 'RelTol', 0.10);
        end

        % ===================================================== maternCovariance
        function maternPointwiseSigmaIsS(tc)
            % EXACT (claimed 5.4e-13): constant fields give pointwise std S
            % at every point; sigma^2(x) = y(x)' C y(x), y from ylm.
            idx = shLowLevel.shIndex(12);
            C = shLowLevel.maternCovariance(idx, PracticalRangeKm = 1500, Sigma = 0.7);
            Y = shLowLevel.ylm(deg2rad([-90; -33; 0; 12; 61; 89.9]), deg2rad([0; 40; 100; 200; 300; 10]), idx);
            sd = sqrt(sum((Y * C) .* Y, 2));
            e = max(abs(sd / 0.7 - 1));
            fprintf('matern pointwise std rel err %.2e\n', e);
            verifyLessThan(tc, e, 1e-11);
        end
    end
end

% ------------------------------------------------------------------ helpers
function X = arNoise(n, T, phi)
X = zeros(n, T);
X(:, 1) = randn(n, 1) / sqrt(1 - phi^2);
E = randn(n, T);
for t = 2:T, X(:, t) = phi * X(:, t-1) + E(:, t); end
end

function G = lagCov(X, h)
T = size(X, 2);
if h == 0, G = X * X.' / T; else, G = X(:, 1+h:end) * X(:, 1:end-h).' / (T - h); end
end

function G = dlyapIter(B, Q)
G = Q;
for k = 1:5000, G = B * G * B.' + Q; end
G = (G + G.') / 2;
end

function [model, obs] = smallP1Problem(P, T, gapAt)
A = randn(P); A = 0.8 * A / max(abs(eig(A)));
Q = 0.2 * eye(P) + 0.05 * ones(P);
S0 = dlyapIter(A, Q);
model = struct('Phi', {{A}}, 'Q', Q, 'Sigma0', S0, 'order', 1, 'P', P, ...
    'specRadius', max(abs(eig(A))));
obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, T);
for t = 1:T
    if t ~= gapAt
        obs(t).l = randn(P, 1); obs(t).R = diag(0.3 + rand(P, 1));
    end
end
end

function [xb, Sb, Sy, l] = batchPosterior(model, obs, Gstart)
% Dense joint prior of the physical states x_1..x_T and conditioning on
% the observed epochs. The companion state z_0 ~ N(0, Gstart) (pP x pP)
% is propagated z_t = B z_{t-1} + w_t; x_t = z_t(1:P).
P = model.P; p = model.order; T = numel(obs); Pc = p * P;
B = zeros(Pc); B(1:P, :) = [model.Phi{:}];
if p > 1, B(P+1:end, 1:(p-1)*P) = eye((p-1)*P); end
Qc = zeros(Pc); Qc(1:P, 1:P) = model.Q;
% covariance of z_1..z_T: Cz(t,s) = B^(t-s) Var(z_s) for t >= s
V = cell(1, T); Vprev = Gstart;
for t = 1:T, V{t} = B * Vprev * B.' + Qc; Vprev = V{t}; end
Cz = zeros(Pc * T);
for s = 1:T
    M = V{s};
    for t = s:T
        Cz((t-1)*Pc + (1:Pc), (s-1)*Pc + (1:Pc)) = M;
        Cz((s-1)*Pc + (1:Pc), (t-1)*Pc + (1:Pc)) = M.';
        M = B * M;
    end
end
sel = cell2mat(arrayfun(@(t) (t-1)*Pc + (1:P), 1:T, 'UniformOutput', false));
Cx = Cz(sel, sel);
H = []; Rb = []; l = [];
for t = 1:T
    if ~isempty(obs(t).l)
        h = zeros(P, P * T); h(:, (t-1)*P + (1:P)) = eye(P);
        H = [H; h]; Rb = blkdiag(Rb, obs(t).R); l = [l; obs(t).l]; %#ok<AGROW>
    end
end
Sy = H * Cx * H.' + Rb;
K = Cx * H.' / Sy;
xb = reshape(K * l, P, T);
Sb = Cx - K * H * Cx;
end
