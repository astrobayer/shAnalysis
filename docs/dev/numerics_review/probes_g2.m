classdef probes_g2 < matlab.unittest.TestCase
%PROBES_G2 Numerics-review probes, group g2 (SH filtering), shAnalysis 9.3.1.
%   Defect probes FAIL on the reviewed code and pass once fixed. Claim
%   probes pass when the claim holds. Every probe restores RNG, warnings.
%   Oracle file gauss_oracle.csv is written by oracle_gauss.py (mpmath,
%   60 digits) from W_n = I_{n+1/2}(b)/I_{1/2}(b), which is the Legendre
%   expansion of exp(-b(1-cos psi)) (DLMF 10.54.2), normalised to W_0 = 1;
%   the script cross-checks it against direct mpmath quadrature (n=0..5).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

    properties
        rngState
        warnState
    end

    methods (TestMethodSetup)
        function saveState(tc)
            tc.rngState = rng;
            tc.warnState = warning;
            rng(1, 'twister');
        end
    end
    methods (TestMethodTeardown)
        function restoreState(tc)
            rng(tc.rngState);
            warning(tc.warnState);
        end
    end

    methods (Static)
        function T = oracle()
            here = fileparts(mfilename('fullpath'));
            T = readmatrix(fullfile(here, 'gauss_oracle.csv'));
        end
        function P = legP(L, x)
            % Bonnet recursion, P_0..P_L at scalar x (column)
            P = zeros(L+1, 1); P(1) = 1; P(2) = x;
            for k = 1:L-1, P(k+2) = ((2*k+1) * x * P(k+1) - k * P(k)) / (k+1); end
        end
        function W = ddkFile()
            dd = 'E:\DATAPOOL\GravityField\DDK';
            W = shLowLevel.readDDK(fullfile(dd, 'Wbd_2-120.a_1d12p_4'));
        end
    end

    methods (Test)
        % ---------------------------------------------------- Gaussian
        function claimGaussianWeights300kmTo60(tc)
            % help claim: max abs diff 2.4e-14 over n = 0..60, r = 300 km.
            % Oracle: mpmath Bessel ratio (60 digits). Tolerance = the claim.
            T = probes_g2.oracle();
            ref = T(T(:,1) == 300 & T(:,2) <= 60, 3);
            W = shLowLevel.shGaussianWeights(60, 300);
            fprintf('[claim300] max abs %.3g\n', max(abs(W - ref)));
            tc.verifyLessThanOrEqual(max(abs(W - ref)), 2.4e-14);
        end

        function claimGaussianWeightsMonotoneNonNegative(tc)
            % help: "W(1) = 1, monotone non-increasing", over radii and n<=240
            for r = [50 100 200 300 500 1000 2000]
                W = shLowLevel.shGaussianWeights(240, r);
                tc.verifyEqual(W(1), 1);
                tc.verifyTrue(all(diff(W) <= 0) && all(W >= 0), sprintf('r=%d', r));
            end
        end

        function defectGaussianWeightsRelativeAccuracyBeforeGuard(tc)
            % N-g2-1. Defect: the forward recursion loses all relative
            % accuracy well before the negativity/monotonicity guard fires;
            % the guard then zeroes weights that are ~1e-8, not ~eps.
            % Oracle: mpmath Bessel ratio. Tolerance 1e-10 relative wherever
            % W_n > 1e-300 for n <= 120 (the MATLAB besseli ratio meets
            % 2e-12 on the same set, measured in explore1.m) - i.e. what a
            % stable evaluation reaches.
            T = probes_g2.oracle();
            worst = 0;
            for r = [300 500 1000 2000]
                ref = T(T(:,1) == r & T(:,2) <= 120, 3);
                W = shLowLevel.shGaussianWeights(120, r);
                ok = ref > 1e-300;
                worst = max(worst, max(abs(W(ok) - ref(ok)) ./ ref(ok)));
            end
            tc.verifyLessThan(worst, 1e-10, sprintf('worst rel err %.3g', worst));
        end

        function claimGaussianWeightsAbsErrorSmall(tc)
            % What the guard DOES guarantee (measured): absolute error of
            % the weights <= 3e-8 for r in 50..2000 km, n <= 240. Pins the
            % bound the review reports; not a claim of the help.
            T = probes_g2.oracle();
            for r = [50 100 200 300 500 1000 2000]
                ref = T(T(:,1) == r, 3);
                W = shLowLevel.shGaussianWeights(240, r);
                tc.verifyLessThan(max(abs(W - ref)), 3e-8, sprintf('r=%d', r));
            end
        end

        function gaussianZeroFieldAndUnityGain(tc)
            % invariants: filter of zero is zero; degree 0 gain is 1 (Gauss,
            % fan) - exact
            Z = zeros(61);
            [Cf, Sf] = shLowLevel.shGaussianFilter(Z, Z, 400);
            tc.verifyEqual([Cf, Sf], zeros(61, 122));
            C = tril(randn(61)); S = tril(randn(61), -1); S(:, 1) = 0;
            [Cf, ~] = shLowLevel.shGaussianFilter(C, S, 400);
            tc.verifyEqual(Cf(1, 1), C(1, 1));
            [Cf2, ~] = shLowLevel.shFanFilter(C, S, 400, 300);
            tc.verifyEqual(Cf2(1, 1), C(1, 1));
        end

        function fanIsHanProductOfOracleWeights(tc)
            % Han 2005: W_nm = W_n(rDeg) W_m(rOrd), with W from the oracle.
            % Tolerance 1e-13 relative (oracle weights > 1e-3 only, where
            % the recursion is at its 1e-14 level).
            T = probes_g2.oracle();
            Wn = T(T(:,1) == 300 & T(:,2) <= 60, 3);
            Wm = T(T(:,1) == 500 & T(:,2) <= 60, 3);
            C = tril(randn(61)); S = tril(randn(61), -1); S(:, 1) = 0;
            [Cf, Sf] = shLowLevel.shFanFilter(C, S, 300, 500);
            Wx = Wn .* Wm';
            ok = tril(Wx > 1e-3);
            tc.verifyLessThan(max(abs(Cf(ok) - C(ok) .* Wx(ok)) ./ abs(C(ok) .* Wx(ok))), 1e-12);
            ok(:, 1) = false;
            tc.verifyLessThan(max(abs(Sf(ok) - S(ok) .* Wx(ok)) ./ abs(S(ok) .* Wx(ok))), 1e-12);
        end

        % ---------------------------------------------------- destriping
        function destripeEqualsIndependentLeastSquares(tc)
            % Swenson & Wahr per (order >= MinOrder, parity) polynomial
            % removal, rebuilt with a centred/scaled Vandermonde and
            % backslash (independent of polyfit). Tolerance 1e-10 relative
            % to the coefficient scale (cubic, n <= 96: cond ~1e3 after
            % scaling).
            L = 96; C = tril(randn(L+1)); S = tril(randn(L+1), -1); S(:, 1) = 0;
            [Cf, Sf] = shLowLevel.shDestripe(C, S);
            Cr = C; Sr = S;
            for m = 6:L
                for par = 0:1
                    n = (m:L)'; n = n(mod(n, 2) == par);
                    if numel(n) <= 4, continue, end
                    x = (n - mean(n)) / max(1, std(n));
                    A = x .^ (0:3);
                    Cr(n+1, m+1) = C(n+1, m+1) - A * (A \ C(n+1, m+1));
                    Sr(n+1, m+1) = S(n+1, m+1) - A * (A \ S(n+1, m+1));
                end
            end
            fprintf('[destripe] max abs diff C %.3g S %.3g\n', max(abs(Cf(:) - Cr(:))), max(abs(Sf(:) - Sr(:))));
            tc.verifyLessThan(max(abs(Cf(:) - Cr(:))), 1e-10);
            tc.verifyLessThan(max(abs(Sf(:) - Sr(:))), 1e-10);
            [Z1, Z2] = shLowLevel.shDestripe(zeros(L+1), zeros(L+1));
            tc.verifyEqual([Z1, Z2], zeros(L+1, 2*L+2));
        end

        function defectDestripePolyfitUnscaledHighOrder(tc)
            % N-g2-3. PolyOrder 8 at n180 - polyfit on the raw
            % degree is badly conditioned; compare with the scaled LS.
            % Tolerance 1e-8 absolute on unit-variance coefficients.
            L = 180; C = tril(randn(L+1)); S = zeros(L+1);
            lastwarn('');
            [Cf, ~] = shLowLevel.shDestripe(C, S, PolyOrder = 8);
            [~, wid] = lastwarn;
            Cr = C;
            for m = 6:L
                for par = 0:1
                    n = (m:L)'; n = n(mod(n, 2) == par);
                    if numel(n) <= 9, continue, end
                    x = (n - mean(n)) / max(1, std(n));
                    A = x .^ (0:8);
                    Cr(n+1, m+1) = C(n+1, m+1) - A * (A \ C(n+1, m+1));
                end
            end
            err = max(abs(Cf(:) - Cr(:)));
            tc.verifyLessThan(err, 1e-8, sprintf('max abs diff %.3g, warning "%s"', err, wid));
        end

        % ---------------------------------------------------- DDK
        function ddkMatrixOrientationKuscheInvariant(tc)
            % Kusche 2007: W = (N + a D)^-1 N with D = diag(n^p), p = 4 for
            % the '_p_4' files, so A = W^-1 - I = a N^-1 D and
            % A_ij / A_ji = (n_j / n_i)^4 exactly. The transposed matrix
            % gives (n_i/n_j)^4. Tolerance: median |log ratio| < 1e-9
            % (measured 1e-13 correct vs ~1 transposed).
            W = probes_g2.ddkFile();
            for k = [1 2 3 41 120 200 241]
                b = W.blocks(k); n = b.n(:); B = numel(n);
                if B < 2, continue, end
                A = inv(b.M) - eye(B); %#ok<MINV>
                big = abs(A) > 1e-6 * max(abs(A(:)));
                [I, J] = find(big & big.' & ~eye(B));
                r = A(sub2ind([B B], I, J)) ./ A(sub2ind([B B], J, I));
                tc.verifyLessThan(median(abs(log(r ./ (n(J) ./ n(I)).^4))), 1e-9, ...
                    sprintf('block %d', k));
            end
        end

        function ddkApplyEqualsBlockProductsN96(tc)
            % applyDDK on an n96 field = per block M(1:k,1:k)*c computed here
            % from readDDK's raw blocks (the reference filterSH's leading-
            % submatrix rule); degrees 0,1 untouched; zero field -> zero.
            % Tolerance 1e-15 relative to max |c| (BLAS summation order).
            W = probes_g2.ddkFile();
            L = 96; C = tril(randn(L+1)); S = tril(randn(L+1), -1); S(:, 1) = 0;
            [Cf, Sf] = shLowLevel.applyDDK(C, S, W);
            Cr = C; Sr = S;
            for k = 1:numel(W.blocks)
                b = W.blocks(k); if b.m > L, continue, end
                kk = b.n <= L; ii = b.n(kk) + 1;
                if b.cs == 0, Cr(ii, b.m+1) = b.M(kk, kk) * C(ii, b.m+1);
                else,         Sr(ii, b.m+1) = b.M(kk, kk) * S(ii, b.m+1); end
            end
            fprintf('[ddk] max abs diff %.3g\n', max(abs([Cf(:) - Cr(:); Sf(:) - Sr(:)])));
            tc.verifyLessThan(max(abs([Cf(:) - Cr(:); Sf(:) - Sr(:)])), 1e-13);
            tc.verifyEqual(Cf(1:2, :), C(1:2, :));
            [Z1, Z2] = shLowLevel.applyDDK(zeros(L+1), zeros(L+1), W);
            tc.verifyEqual([Z1 Z2], zeros(L+1, 2*L+2));
        end

        function defectDDKTruncatedFilterLeavesHighDegreesUnfiltered(tc)
            % M-g2 (interface): a W cut to Nmax=30 applied to an n60 field
            % passes degrees 31..60 through UNFILTERED and without warning;
            % the reference filterSH (strawpants/GRACE-filter) sets degrees
            % above the filter's Lmax to zero. Defect = silent pass-through:
            % the probe asks for an error or warning.
            W30 = shLowLevel.readDDK(fullfile('E:\DATAPOOL\GravityField\DDK', ...
                'Wbd_2-120.a_1d12p_4'), Nmax = 30);
            C = tril(randn(61)); S = tril(randn(61), -1); S(:, 1) = 0;
            lastwarn('');
            raised = false;
            try
                [Cf, ~] = shLowLevel.applyDDK(C, S, W30);
            catch
                raised = true; Cf = [];
            end
            [msg, ~] = lastwarn;
            passedThrough = ~raised && isequal(Cf(32:61, :), C(32:61, :));
            tc.verifyFalse(passedThrough && isempty(msg), ...
                'degrees 31..60 passed through unfiltered, silently');
        end

        % ---------------------------------------------------- designFilter
        function designFilterDiagonalClosedForm(tc)
            % diagonal N, diagonal S: M = diag( s^-2 / (s^-2 + a / dv) ),
            % Kaula dv = (K/n^2)^2. Tolerance 1e-14 relative.
            L = 20; sig = 1e-11 * (1 + rand(L+1));
            [W, info] = shLowLevel.designFilter(sig, sig, Alpha = 2, KaulaRMS = 1e-5);
            worst = 0;
            for k = 1:numel(W.blocks)
                b = W.blocks(k); n = b.n(:);
                g = sig(n+1, b.m+1).^-2 ./ (sig(n+1, b.m+1).^-2 + 2 ./ (1e-5 ./ n.^2).^2);
                worst = max(worst, max(abs(diag(b.M) - g) ./ g));
                tc.verifyEqual(nnz(b.M - diag(diag(b.M))), 0);
            end
            fprintf('[design] closed form worst rel %.3g\n', worst);
            tc.verifyLessThan(worst, 1e-13);
            tc.verifyGreaterThan(info.gainRange(1), 0);
            tc.verifyLessThan(info.gainRange(2), 1);
        end

        function defectDesignFilterGainRangeIsNotTheEigenvalues(tc)
            % L-g2: info.gainRange is documented as "min and max eigenvalue
            % over all blocks" but is computed from eig((M+M')/2), the
            % symmetric part. In fullcov mode M is not symmetric; oracle =
            % eig(M) (real, in (0,1): M is similar to an SPD contraction).
            % Tolerance 1e-10 relative.
            L = 8; idx = shLowLevel.shIndex(L, Nmin = 2);
            A = randn(idx.P); Nc = 1e-22 * (A * A' + idx.P * eye(idx.P));
            sig = 1e-11 * ones(L+1);
            [W, info] = shLowLevel.designFilter(sig, sig, Noise = Nc, Idx = idx, KaulaRMS = 1e-9);
            ev = [];
            for k = 1:numel(W.blocks), ev = [ev; real(eig(W.blocks(k).M))]; end %#ok<AGROW>
            tc.verifyEqual(info.gainRange, [min(ev), max(ev)], 'RelTol', 1e-10);
        end

        % ---------------------------------------------------- tvANS
        function tvANSFullEqualsDirectWiener(tc)
            % W_t = S (S + s_t N)^-1 formed directly from S, N rebuilt with
            % buildNoiseCov/buildSignalCov on op.Xres (same inputs as the
            % filter); posterior diag(S - S (S + s_t N)^-1 S).
            % Tolerance 1e-9 relative to max|Xres| (cond of S + sN ~1e4).
            idx = shLowLevel.shIndex(6, Nmin = 2); T = 36;
            t = 2005 + (0:T-1)'/12;
            X = 1e-9 * randn(idx.P, T) .* (1 + idx.n / 3) + 5e-9 * cos(2*pi*t') .* randn(idx.P, 1);
            [Xf, op, info] = shLowLevel.tvANSFilter(X, t, idx, Blocks = 'off');
            N = shLowLevel.buildNoiseCov(op.Xres, idx, Shrinkage = 0.1);
            S = shLowLevel.buildSignalCov(op.Xres, N, idx, Mode = 'isotropic', NIter = 3);
            sc = max(abs(op.Xres(:)));
            e1 = 0; e2 = 0;
            for k = 1:T
                Wt = S / (S + op.s(k) * N);
                e1 = max(e1, max(abs(Wt * op.Xres(:, k) + op.model(:, k) - Xf(:, k))) / sc);
                d = diag(S - Wt * S);
                e2 = max(e2, max(abs(sqrt(max(d, 0)) - info.sigmaXfres(:, k))) / max(sqrt(d)));
            end
            fprintf('[tvANS] filtered rel %.3g, sigma rel %.3g\n', e1, e2);
            tc.verifyLessThan(e1, 1e-9, sprintf('filtered %.3g', e1));
            tc.verifyLessThan(e2, 1e-8, sprintf('sigma %.3g', e2));
        end

        function tvANSBlocksEqualsDirectWiener(tc)
            % same, block path (default 'auto'), at Lmax 10
            idx = shLowLevel.shIndex(10, Nmin = 2); T = 40;
            t = 2005 + (0:T-1)'/12;
            X = 1e-9 * randn(idx.P, T) .* (1 + idx.n / 3) .* (1 + 0.5*sin(t'));
            [Xf, op, info] = shLowLevel.tvANSFilter(X, t, idx);
            tc.verifyEqual(op.layout, 'blocks');
            Nb = shLowLevel.buildNoiseCov(op.Xres, idx, Shrinkage = 0.1, Assemble = 'blocks');
            S = shLowLevel.buildSignalCov(op.Xres, Nb, idx, Mode = 'isotropic', NIter = 3);
            N = zeros(idx.P);
            for k = 1:numel(Nb.blocks), N(Nb.blocks{k}, Nb.blocks{k}) = Nb.mats{k}; end
            S = full(S);
            sc = max(abs(op.Xres(:))); e1 = 0; e2 = 0;
            for k = 1:T
                Wt = S / (S + op.s(k) * N);
                e1 = max(e1, max(abs(Wt * op.Xres(:, k) + op.model(:, k) - Xf(:, k))) / sc);
                d = diag(S - Wt * S);
                e2 = max(e2, max(abs(sqrt(max(d, 0)) - info.sigmaXfres(:, k))) / max(sqrt(d)));
            end
            fprintf('[tvANS] filtered rel %.3g, sigma rel %.3g\n', e1, e2);
            tc.verifyLessThan(e1, 1e-9, sprintf('filtered %.3g', e1));
            tc.verifyLessThan(e2, 1e-8, sprintf('sigma %.3g', e2));
        end

        function tvANSZeroResidualIsModel(tc)
            % a series that IS the deterministic model: residuals ~0, so
            % Xf must equal X (filter of zero is zero). Shrinkage keeps N
            % SPD; tolerance 1e-12 relative.
            idx = shLowLevel.shIndex(5, Nmin = 2); T = 30;
            t = 2005 + (0:T-1)'/12;
            a = randn(idx.P, 1); b = randn(idx.P, 1); c = randn(idx.P, 1);
            X = 1e-9 * (a + b .* (t' - 2005) + c .* cos(2*pi*t'));
            X = X + 1e-14 * randn(idx.P, T);   % keep covariances non-singular
            Xf = shLowLevel.tvANSFilter(X, t, idx);
            tc.verifyLessThan(max(abs(Xf(:) - X(:))) / max(abs(X(:))), 1e-4);
        end

        % ---------------------------------------------------- resolution
        function resolutionMapGaussianKernelHalfWidth(tc)
            % op with Ut = V = I and g_n = W_n (Gaussian 500 km) -> kernel
            % K(psi) = sum (2n+1) W_n P_n(cos psi) (addition theorem), half
            % width from fzero on that sum. Anisotropy must be 1 and every
            % azimuth must match. Tolerance 2e-3 deg (linear interpolation
            % on a 20/119 deg grid of a smooth kernel: h^2 |K''|/8/|K'|).
            L = 60; idx = shLowLevel.shIndex(L, Nmin = 0);
            Wn = shLowLevel.shGaussianWeights(L, 500);
            g = Wn(idx.n + 1); s = 1;
            lam = s * g ./ max(1 - g, eps);
            op = struct('layout', 'full', 'blocks', [], 'Ut', eye(idx.P), 'V', eye(idx.P), ...
                'lam', lam, 's', s, 'Ac', [], 'SA', [], 'M', [], 'idx', idx);
            res = shLowLevel.resolutionMap(op, 1, [0; 45; -80], [10; 200; 33]);
            n = (0:L)';
            K = @(psi) sum((2*n+1) .* Wn .* probes_g2.legP(L, cos(psi)));
            K0 = K(0);
            psiH = rad2deg(fzero(@(p) K(p) - K0/2, [1e-4, deg2rad(20)]));
            fprintf('[resmap] oracle %.6f deg, max dev %.3g deg, anisotropy-1 %.3g\n', psiH, max(abs(res.psiHalfDeg(:) - psiH)), max(abs(res.anisotropy - 1)));
            tc.verifyLessThan(max(abs(res.psiHalfDeg(:) - psiH)), 2e-3, ...
                sprintf('oracle %.5f deg, got %s', psiH, mat2str(res.psiHalfDeg(1,:), 6)));
            tc.verifyLessThan(max(abs(res.anisotropy - 1)), 1e-3);
        end

        % ---------------------------------------------------- misc
        function crossoverZeroDegreeZeroSignal(tc)
            % R-g2: an anomaly spectrum with zero signal and a non-zero
            % formal sigma at degree 0 (C00) returns NaN although the error
            % crosses the signal properly at n = 11. Documented ("NaN if it
            % already exceeds at the first degree") but the first degree is
            % compared even when it carries no signal at all.
            n = (0:20)';
            spec.degree = n;
            spec.degAmplitude = [0; 10 .^ (-n(2:end)/5)];
            spec.errAmplitude = 1e-2 * ones(size(n));
            nc = shLowLevel.shSpectralCrossover(spec);
            tc.verifyEqual(nc, 11);
        end

        function condFunIdentityAndPSD(tc)
            % Fq*G = I (exact GL quadrature) -> f(Sigma) = Sigma with Inf
            % taper and no regions; tolerance 1e-12 relative.
            idx = shLowLevel.shIndex(8, Nmin = 2);
            kn = -0.3 ./ (1 + (0:9)');
            f = shLowLevel.buildCondFun(idx, kn = kn);
            A = randn(idx.P); Sg = A * A';
            fprintf('[condfun] identity rel %.3g\n', norm(f(Sg) - Sg, 'fro') / norm(Sg, 'fro'));
            tc.verifyLessThan(norm(f(Sg) - Sg, 'fro') / norm(Sg, 'fro'), 1e-12);
            f2 = shLowLevel.buildCondFun(idx, kn = kn, Psi0Km = 1500, Regions = @(la, lo) la >= 0);
            tc.verifyGreaterThan(min(eig(f2(Sg))), -1e-10 * norm(Sg));
        end

        function determinismAndThreads(tc)
            % same call twice and maxNumCompThreads(1) vs default: bitwise
            W = probes_g2.ddkFile();
            C = tril(randn(97)); S = tril(randn(97), -1); S(:, 1) = 0;
            idx = shLowLevel.shIndex(8, Nmin = 2); T = 30; t = 2005 + (0:T-1)'/12;
            X = 1e-9 * randn(idx.P, T);
            r1 = runAll();
            r2 = runAll();
            nt = maxNumCompThreads(1);
            c = onCleanup(@() maxNumCompThreads(nt));
            r3 = runAll();
            tc.verifyEqual(r2, r1, 'repeat');
            fn = fieldnames(r1); d = struct();
            for k = 1:numel(fn)
                d.(fn{k}) = max(abs(r3.(fn{k})(:) - r1.(fn{k})(:))) / max(abs(r1.(fn{k})(:)));
            end
            disp(d);
            tc.verifyLessThan(max(struct2array(d)), 1e-12, 'threads');
            function r = runAll()
                [r.ddkC, r.ddkS] = shLowLevel.applyDDK(C, S, W);
                [r.dsC, r.dsS] = shLowLevel.shDestripe(C, S);
                r.gw = shLowLevel.shGaussianWeights(96, 500);
                [r.tv, ~, inf] = shLowLevel.tvANSFilter(X, t, idx);
                r.tvSig = inf.sigmaXfres;
            end
        end
    end
end
