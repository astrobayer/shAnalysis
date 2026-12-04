classdef probes_g1 < matlab.unittest.TestCase
    % Numerics-review probes, group g1 (Legendre / synthesis / analysis /
    % kernels / rotation / sea level). A probe named N_/R_/L_ is a DEFECT
    % probe: it FAILS on 9.3.1 and passes once fixed. A probe named C_ checks
    % an accuracy CLAIM and passes when the claim holds. Every probe prints
    % its measured number with fprintf so the log carries the evidence.
    %   Developed by Matthias Weigelt with the help of Claude (Fable 5).
    properties
        here
        rngState
        warnState
        nThreads
    end
    methods (TestClassSetup)
        function saveState(tc)
            tc.here = fileparts(mfilename('fullpath'));
            tc.rngState = rng;
            tc.warnState = warning;
            tc.nThreads = maxNumCompThreads;
            rng(1, 'twister');
        end
    end
    methods (TestClassTeardown)
        function restoreState(tc)
            rng(tc.rngState); warning(tc.warnState); maxNumCompThreads(tc.nThreads);
        end
    end
    methods (Static)
        function [C, S] = kaulaField(L, seed)
            % random field with Kaula-rule degree amplitudes 1e-5/n^2 (seeded)
            s0 = rng; rng(seed, 'twister');
            C = zeros(L+1); S = zeros(L+1);
            for n = 2:L
                C(n+1, 1:n+1) = randn(1, n+1) * 1e-5 / n^2;
                S(n+1, 2:n+1) = randn(1, n) * 1e-5 / n^2;
            end
            rng(s0);
        end
    end
    methods (Test)
        % ================================================== DEFECT PROBES
        function N_synthesisPointsClenshawHighDegree(tc)
            % Oracle: the "direct" path of the same function (Pbar from the
            % scaled legendreALF, itself checked against mpmath in
            % C_legendreALFvsMpmath). Tolerance 1e-12 relative to the field
            % RMS: the help claims both paths are "within a few tens of eps".
            % Default Method "auto" = "clenshaw". Expected now: NaN at
            % |lat| >= 60 deg for nmax 2190 (unscaled Clenshaw sums overflow).
            [C, S] = probes_g1.kaulaField(2190, 1);
            GM = 3.986004415e14; R = 6378136.3;
            lat = [0; 45; 60; 70; 89]; lon = 10 * ones(5, 1); r = R * ones(5, 1);
            va = shLowLevel.synthesisPoints(C, S, GM, R, lat, lon, r);           % auto
            vd = shLowLevel.synthesisPoints(C, S, GM, R, lat, lon, r, Method = "direct");
            fprintf('[N_synthesisPointsClenshawHighDegree] auto: %s | direct: %s\n', ...
                mat2str(va', 6), mat2str(vd', 6));
            tc.verifyTrue(all(isfinite(va)), 'clenshaw/auto returned non-finite values');
            tc.verifyEqual(va, vd, 'AbsTol', 1e-12 * rms(vd));
        end

        function N_analysisResidRMSMissesHighOrders(tc)
            % Oracle: the residual computed directly, grid - synthesis(C,S),
            % on the same ring grid (definition of info.residRMS in the help:
            % "RMS of the post-fit residuals"). A pure cos(12 lambda) signal
            % analysed with nmax = 10 is orthogonal to every order <= 10, so
            % the true residual RMS is the signal RMS; residRMS must match to
            % 1e-12 relative.
            L = 10; lat = linspace(-80, 80, 24); lon = (0:39) * 9;
            g = cosd(lat') .^ 12 .* cosd(12 * lon);     % order 12 > nmax
            [C, S, info] = shLowLevel.shAnalysisGrid(g, lat, lon, L, GM = 1, R = 1);
            gfit = shLowLevel.shSynthesis(C, S, 1, 1, lat, lon, Method = "direct");
            trueRMS = sqrt(mean((g - gfit) .^ 2, 'all'));
            fprintf('[N_analysisResidRMSMissesHighOrders] residRMS = %.3e, true = %.3e\n', ...
                info.residRMS, trueRMS);
            tc.verifyEqual(info.residRMS, trueRMS, 'RelTol', 1e-12);
        end

        function N_kaulaRegularisationDependsOnGridUnits(tc)
            % Oracle: linearity. Changing the grid unit (m -> mm) must scale
            % the estimated Stokes coefficients by 1e-3 back; a regulariser
            % that encodes a data sigma of "1 grid unit" breaks it. The
            % tolerance 1e-10 is far above round-off.
            L = 30; [C0, S0] = probes_g1.kaulaField(L, 2);
            lat = linspace(-88, 88, 46); lon = (0:63) * 360/64;
            R = 6378136.3; GM = 3.986004415e14;
            g = shLowLevel.shSynthesis(C0, S0, GM, R, lat, lon);              % geoid, m
            s0 = rng; rng(3, 'twister'); g = g + 1e-3 * randn(size(g)); rng(s0);
            [Cm, ~] = shLowLevel.shAnalysisGrid(g, lat, lon, L, Kaula = 1);
            [Cmm, ~] = shLowLevel.shAnalysisGrid(1e3 * g, lat, lon, L, Kaula = 1, R = R * 1e3);
            d = max(abs(Cmm(:) - Cm(:))) / max(abs(Cm(:)));
            fprintf('[N_kaulaRegularisationDependsOnGridUnits] max rel change m vs mm: %.3e\n', d);
            tc.verifyLessThan(d, 1e-10);
        end

        function R_deformationCMFrameLoveNumbersGiveNaN(tc)
            % Oracle: kernelFactors' own contract - 1+kn = 0 must be refused
            % with an identified error (shLowLevel:kernelFactors:badLoveNumbers),
            % never a silent NaN field. Here kn(2) = -1 (CM-frame k1, as in
            % GROOPS ak135 files per kernelFactors' comment), the degree-1
            % coefficients are ZERO, default Nmin = 1.
            L = 10; [C, S] = probes_g1.kaulaField(L, 4);
            kn = -0.3 ./ (1:L+1)'; kn(1) = 0; kn(2) = -1;
            hn = -1 * ones(L+1, 1); ln = 0.1 * ones(L+1, 1);
            caught = '';
            try
                up = shLowLevel.shSynthesisDeformation(C, S, 6378136.3, -60:30:60, 0:90:270, ...
                    kn = kn, hn = hn, ln = ln);
                fprintf('[R_deformationCMFrameLoveNumbersGiveNaN] NaN fraction = %.2f\n', mean(isnan(up(:))));
            catch e
                caught = e.identifier; up = [];
            end
            tc.verifyTrue(~isempty(caught) || all(isfinite(up(:))), ...
                'CM-frame kn gave a non-finite deformation field without an error');
        end

        function R_seaLevelFingerprintCMFrameLoveNumbersGiveNaN(tc)
            % Same contract as above for the sea-level equation (sleSolve).
            L = 8; idx = shLowLevel.shIndex(L, Nmin = 0);
            kn = -0.3 ./ (1:L+1)'; kn(1) = 0; kn(2) = -1;
            hn = -1 * ones(L+1, 1);
            ocean = @(la, lo) double(la < 0);
            load_ = @(la, lo) -100 * double(la > 50);
            caught = '';
            try
                S = shLowLevel.seaLevelFingerprint(load_, ocean, idx, kn = kn, hn = hn);
                fprintf('[R_seaLevelFingerprintCMFrame] NaN fraction = %.2f\n', mean(isnan(S(:))));
            catch e
                caught = e.identifier; S = [];
            end
            tc.verifyTrue(~isempty(caught) || all(isfinite(S(:))), ...
                'CM-frame kn gave a non-finite sea-level field without an error');
        end

        % ================================================== CLAIM PROBES
        function N_legendreALFvsMpmathNearPole(tc)
            % Oracle: mpmath.legenp at 60 digits, normalisation from the
            % definition (ref_mpmath.py, written from H&M 1-62, not from the
            % MATLAB). Claim (help): agreement to machine precision for
            % moderate n, overflow-free to 2190 at all latitudes, and the
            % sum rule to 3e-11 at n=2190, lat 89.99. Tolerance: that 3e-11,
            % relative to max(|ref|, 1) (the absolute floor: Pbar
            % values below 1 are summands of O(1) quantities).
            ref = readmatrix(fullfile(tc.here, 'ref_alf.csv'));
            worst = 0;
            for k = 1:size(ref, 1)
                n = ref(k, 1); m = ref(k, 2); la = ref(k, 3);
                P = shLowLevel.legendreALF(n, deg2rad(la));
                e = abs(P(n+1, m+1) - ref(k, 4)) / max(abs(ref(k, 4)), 1);
                fprintf('[N_legendreALFvsMpmathNearPole] n=%4d m=%4d lat=%7.2f err=%.2e (%.1f eps)\n', ...
                    n, m, la, e, e / eps);
                worst = max(worst, e);
            end
            tc.verifyLessThan(worst, 3e-11);
        end

        function N_legendreSumRuleNearPolesClaim(tc)
            % Oracle: addition theorem sum_m Pbar_nm^2 = 2n+1 (exact identity).
            % Claim (help): 3e-11 relative at n = 2190, lat 89.99 deg.
            worst = 0;
            for la = [0 30 60 85 89 89.99 89.9999 90 - 1e-7 -89.99]
                P = shLowLevel.legendreALF(2190, deg2rad(la));
                n = (0:2190)';
                s = sum(P .^ 2, 2) ./ (2*n + 1);
                e = max(abs(s - 1));
                fprintf('[N_legendreSumRuleNearPolesClaim] lat=%.7f max rel err over n=0..2190: %.2e (%.0f eps)\n', ...
                    la, e, e/eps);
                worst = max(worst, e);
            end
            tc.verifyLessThan(worst, 3e-11);
        end

        function C_legendreALFDerivVsComplexStep(tc)
            % Oracle: complex-step derivative d/dphi Im(P(phi + i h))/h,
            % h = 1e-30 (exact to round-off, no subtraction). legendreALF line 31
            % uses lat(:)' (CONJUGATE transpose), so the imaginary part flips
            % sign - hence + imag below (a probe artefact, not a defect). It is
            % analytic in phi (sin, cos, products). D2 by complex step of D.
            % Claim (help): "exact" stencil. Tolerance 1e-11 relative to
            % max|D| per latitude (sum-rule level of the recursion).
            L = 360; h = 1e-30; worst = [0 0];
            for la = deg2rad([-75 -10 0.3 33 60 88])
                [~, D, D2] = shLowLevel.legendreALFDeriv(L, la);
                [~, Dc] = shLowLevel.legendreALFDeriv(L, la + 1i*h);
                Pc = shLowLevel.legendreALF(L, la + 1i*h);
                e1 = max(abs(D + imag(Pc)/h), [], 'all') / max(abs(D), [], 'all');
                e2 = max(abs(D2 + imag(Dc)/h), [], 'all') / max(abs(D2), [], 'all');
                worst = max(worst, [e1 e2]);
            end
            fprintf('[C_legendreALFDerivVsComplexStep] L=360 D rel %.2e, D2 rel %.2e\n', worst);
            tc.verifyLessThan(worst, [1e-11 1e-11]);
        end

        function C_gaussLegendreExactness(tc)
            % Oracle: int_{-1}^{1} P_j(x) dx = 2 delta_j0 (exact), P_j from
            % the three-term Bonnet recursion written here. Claim (help):
            % exact to degree 2N-1. Tolerance 100 eps (absolute; |P_j| <= 1).
            worst = 0;
            for N = [5 64 361 1000]
                [x, w] = shLowLevel.gaussLegendre(N);
                p0 = ones(N, 1); p1 = x; acc = abs(sum(w) - 2);
                acc = max(acc, abs(w' * p1));
                for j = 2:2*N-1
                    p2 = ((2*j-1) * x .* p1 - (j-1) * p0) / j;
                    acc = max(acc, abs(w' * p2)); p0 = p1; p1 = p2;
                end
                fprintf('[C_gaussLegendreExactness] N=%4d max |quad - exact| = %.2e (%.0f eps)\n', N, acc, acc/eps);
                worst = max(worst, acc);
            end
            tc.verifyLessThan(worst, 100 * eps);
        end

        function C_normalFieldCSvsMpmath(tc)
            % Oracle: H&M 2-90/2-92 in mpmath at 60 digits (ref_mpmath.py)
            % and the published TR8350.2 values (12 digits). Claim: "to all
            % published digits". Tolerance: 0.5 unit in the 12th digit
            % (rel 5e-12 for C20).
            ref = readmatrix(fullfile(tc.here, 'ref_normal.csv'), 'OutputType', 'string');
            sys = ["WGS84", "GRS80"]; worst = 0;
            for k = 1:2
                [Cn, info] = shLowLevel.normalFieldCS(8, System = sys(k));
                r = double(ref(k, 2:end));
                got = [info.J2, Cn(3), Cn(5), Cn(7), Cn(9)];
                e = abs(got - r) ./ abs(r);
                fprintf('[C_normalFieldCSvsMpmath] %s rel err J2,C20,C40,C60,C80: %s\n', sys(k), mat2str(e, 3));
                worst = max(worst, max(e(1:2)));
            end
            tc.verifyLessThan(worst, 5e-12);
        end

        function C_analysisRoundTripGaussLegendre(tc)
            % Oracle: exactness of the ring analysis for band-limited data
            % (invariant: analysis(synthesis(x)) = x). Claim (help):
            % 8.7e-15 in Python. Measured on GL rings at L = 180, relative
            % to max|C|; tolerance 1e-12 (claim x ~100 for the larger L).
            L = 180; [C0, S0] = probes_g1.kaulaField(L, 5); C0(1,1) = 0;
            [xg, ~] = shLowLevel.gaussLegendre(L + 1);
            lat = asind(xg'); lon = (0:2*L+1) * 360 / (2*L+2);
            g = shLowLevel.shSynthesis(C0, S0, 1, 1, lat, lon, Quantity = "none");
            [C, S] = shLowLevel.shAnalysisGrid(g, lat, lon, L, Quantity = "none");
            e = max(abs([C(:) - C0(:); S(:) - S0(:)])) / max(abs(C0(:)));
            fprintf('[C_analysisRoundTripGaussLegendre] L=180 rel %.2e\n', e);
            tc.verifyLessThan(e, 1e-12);
        end

        function C_parsevalOnGaussGrid(tc)
            % Oracle: Parseval for 4pi-normalised harmonics,
            % (1/4pi) int f^2 = sum (C^2 + S^2), quadrature exact on the GL
            % grid of synthesisMatrix (degree 2L integrand). Tolerance 1e-13.
            L = 60; [C0, S0] = probes_g1.kaulaField(L, 6); C0(1,1) = 1e-5;
            idx = shLowLevel.shIndex(L, Nmin = 0);
            [~, w, grid] = shLowLevel.synthesisMatrix(idx, GridOnly = true);
            g = shLowLevel.shSynthesis(C0, S0, 1, 1, grid.latDeg, grid.lonDeg, Quantity = "none");
            lhs = sum(w .* reshape(g.', [], 1) .^ 2);
            rhs = sum(C0(:).^2 + S0(:).^2);
            e = abs(lhs - rhs) / rhs;
            fprintf('[C_parsevalOnGaussGrid] rel %.2e\n', e);
            tc.verifyLessThan(e, 1e-13);
        end

        function C_synthesisMatrixOrthonormal(tc)
            % Oracle: discrete orthonormality Y' diag(w) Y = I (exact GL
            % quadrature). Claim (help): machine precision.
            idx = shLowLevel.shIndex(30, Nmin = 0);
            [Y, w] = shLowLevel.synthesisMatrix(idx);
            e = max(abs(Y' * (w .* Y) - eye(idx.P)), [], 'all');
            fprintf('[C_synthesisMatrixOrthonormal] L=30 max |A*Y - I| = %.2e (%.0f eps)\n', e, e/eps);
            tc.verifyLessThan(e, 1e-13);
        end

        function C_shSynthesisPathsAgree(tc)
            % Oracle: invariants between the three summation paths (direct,
            % FFT, banded) - same series; banded claims bitwise equality.
            L = 120; [C, S] = probes_g1.kaulaField(L, 7);
            lat = -89.5:1:89.5; lon = 0.5:1:359.5;
            gD = shLowLevel.shSynthesis(C, S, 3.986004415e14, 6378136.3, lat, lon, Method = "direct");
            gF = shLowLevel.shSynthesis(C, S, 3.986004415e14, 6378136.3, lat, lon, Method = "fft");
            gB = shLowLevel.shSynthesis(C, S, 3.986004415e14, 6378136.3, lat, lon, Method = "direct", MaxMemGB = 1e-3);
            eF = max(abs(gF - gD), [], 'all') / max(abs(gD), [], 'all');
            eB = max(abs(gB - gD), [], 'all');
            fprintf('[C_shSynthesisPathsAgree] fft vs direct rel %.2e; banded vs monolithic abs %.2e\n', eF, eB);
            tc.verifyLessThan(eF, 1e-13);
            tc.verifyEqual(gB, gD);
        end

        function C_gradientTensorLaplace(tc)
            % Oracle: Laplace, trace(G) = 0 (exact). Claim (help): 7e-16 of
            % max|G| in Python. Tolerance 1e-13.
            L = 120; [C, S] = probes_g1.kaulaField(L, 8);
            [~, info] = shLowLevel.shSynthesisGradientTensor(C, S, 3.986004415e14, ...
                6378136.3, -85:5:85, 0:5:355, Height = 250e3);
            fprintf('[C_gradientTensorLaplace] maxTraceResidual = %.2e\n', info.maxTraceResidual);
            tc.verifyLessThan(info.maxTraceResidual, 1e-13);
        end

        function C_geodeticGeocentricVsECEF(tc)
            % Oracle: independent ECEF geometry. A surface point at geodetic
            % phi: x = N cos phi, z = N (1-e2) sin phi, N = a/sqrt(1-e2 sin^2);
            % geocentric psi = atan2(z, x); radius = hypot(x, z).
            a = 6378137; f = 1/298.257223563; e2 = f*(2-f);
            phi = (-90:0.25:90)';
            N = a ./ sqrt(1 - e2 * sind(phi).^2);
            x = N .* cosd(phi); z = N .* (1 - e2) .* sind(phi);
            psi = atan2d(z, x); r = hypot(x, z);
            e1 = max(abs(shLowLevel.geodetic2geocentric(phi) - psi));
            e2b = max(abs(shLowLevel.geocentric2geodetic(psi) - phi));
            e3 = max(abs(shLowLevel.ellipsoidRadius(psi) - r));
            fprintf('[C_geodeticGeocentricVsECEF] gd->gc %.2e deg, gc->gd %.2e deg, r %.2e m\n', e1, e2b, e3);
            tc.verifyLessThan([e1 e2b e3], [1e-12 1e-12 1e-8]);
        end

        function C_opApplyAdjoint(tc)
            % Oracle: adjoint identity <W x, y> = <x, W' y> for the
            % constrained operator built as tvANSFilter builds it
            % (SA = S*Ac, M = Ac'*S*Ac), and for the block layout.
            s0 = rng; rng(9, 'twister');
            P = 40; K = 40; q = 3;
            V = randn(P, K); Ut = randn(K, P); lam = rand(K, 1) + 0.1;
            Sm = randn(P); Sm = Sm * Sm' + eye(P); Ac = randn(P, q);
            op = struct('V', V, 'Ut', Ut, 'lam', lam, 's', [0.5 2], 'Ac', Ac, ...
                'SA', Sm * Ac, 'M', Ac' * Sm * Ac);
            x = randn(P, 2); y = randn(P, 2);
            Wx = shLowLevel.opApply(op, x, 2); Wty = shLowLevel.opApply(op, y, 2, 'transp');
            e1 = abs(sum(Wx .* y, 'all') - sum(x .* Wty, 'all')) / norm(Wx(:)) / norm(y(:));
            b1 = struct('rows', 1:20, 'V', randn(20), 'Ut', randn(20), 'lam', rand(20,1)+0.1);
            b2 = struct('rows', 21:40, 'V', randn(20), 'Ut', randn(20), 'lam', rand(20,1)+0.1);
            opb = struct('layout', 'blocks', 'blocks', [b1 b2], 'lam', lam, 's', [0.5 2]);
            Wx = shLowLevel.opApply(opb, x, 1); Wty = shLowLevel.opApply(opb, y, 1, 'transp');
            e2 = abs(sum(Wx .* y, 'all') - sum(x .* Wty, 'all')) / norm(Wx(:)) / norm(y(:));
            rng(s0);
            fprintf('[C_opApplyAdjoint] constrained %.2e, blocks %.2e\n', e1, e2);
            tc.verifyLessThan([e1 e2], [1e-12 1e-12]);
        end

        function C_spatialStatsTaylorIdentity(tc)
            % Oracle: crmsd^2 = stdA^2 + stdB^2 - 2 stdA stdB corr (exact).
            s0 = rng; rng(10, 'twister');
            lat = -89:2:89; lon = 0:2:358;
            A = randn(numel(lat), numel(lon)); B = 0.5 * A + randn(size(A)) + 0.3;
            rng(s0);
            st = shLowLevel.spatialStats(A, B, lat, lon);
            e = abs(st.crmsd^2 - (st.stdA^2 + st.stdB^2 - 2*st.stdA*st.stdB*st.corr));
            fprintf('[C_spatialStatsTaylorIdentity] %.2e\n', e);
            tc.verifyLessThan(e, 1e-14);
        end

        function C_signalVarianceKaulaRecovery(tc)
            % Oracle: synthetic stack whose DEGREE RMS is a*l^b exactly in
            % expectation (per-coefficient sigma = a l^b / sqrt(2l+1)).
            % Claim (help): "a bias-free to 3%". 20 years x 12 months.
            a = 2e-9; b = -1.2; L = 60; T = 240;
            s0 = rng; rng(11, 'twister');
            Cs = zeros(L+1, L+1, T); Ss = Cs;
            for l = 2:L
                sc = a * l^b / sqrt(2*l + 1);
                Cs(l+1, 1:l+1, :) = sc * randn(1, l+1, T);
                Ss(l+1, 2:l+1, :) = sc * randn(1, l, T);
            end
            rng(s0);
            ep = 2003 + ((0:T-1)' + 0.5) / 12;
            ab = shLowLevel.signalVarianceKaula(Cs, Ss, ep);
            ea = max(abs(ab(:, 1) / a - 1)); eb = max(abs(ab(:, 2) - b));
            fprintf('[C_signalVarianceKaulaRecovery] max |a/a0-1| = %.3f, max |b-b0| = %.3f\n', ea, eb);
            tc.verifyLessThan(ea, 0.03 + 0.05);   % 3% bias + the stated single-month scatter share
        end

        function C_rotationExcitationNormalisation(tc)
            % Oracle (derivation): I13 = -sqrt(5/3) M R^2 C21bar (unnormalised
            % C21 = N21 C21bar, N21 = sqrt(2*5*1!/3!) = sqrt(5/3)), and
            % chi1 = 1.098 I13 / ((1+k2)(C-A)) (Chen & Wilson 2003 eq. 1).
            % With C-A = J2 M aE^2 (IERS 2010 Table 1.1) the scale reduces
            % to -1.098 sqrt(5/3) / ((1+k2) J2) rad per unit C21bar.
            kn = [0; 0; -0.3054];
            [~, info] = shLowLevel.rotationExcitation(1e-10 * [1; -1], [0; 0], kn = kn);
            expect = -1.098 * sqrt(5/3) / ((1 - 0.3054) * 1.0826359e-3) * (180/pi*3600e3);
            e = abs(info.polarScale / expect - 1);
            fprintf('[C_rotationExcitationNormalisation] polarScale %.6e mas/unit, rel diff %.2e\n', info.polarScale, e);
            tc.verifyLessThan(e, 1e-12);
        end

        function C_legendreCachedParityBitwise(tc)
            % Oracle: P(-lat) = (-1)^(n+m) P(lat) is exact in floating point
            % (negating t is exact); the cache must equal legendreALF bitwise,
            % and a vector with the same key (count, sum, ends) but different
            % interior must miss the cache.
            shLowLevel.legendreCached('clear');
            la1 = deg2rad([-30 -10 10 30]);
            la2 = deg2rad([-30 -12 12 30]);            % same n, sum, first, last
            P1 = shLowLevel.legendreCached(50, la1);
            P2 = shLowLevel.legendreCached(50, la2);
            tc.verifyEqual(P1, shLowLevel.legendreALF(50, la1));
            tc.verifyEqual(P2, shLowLevel.legendreALF(50, la2));
            shLowLevel.legendreCached('clear');
        end

        function L_threadInvariance(tc)
            % Reliability: main outputs with 1 thread vs the default count.
            % Reported as the max abs difference; bitwise equality expected
            % for elementwise kernels, rounding-level for BLAS reductions.
            L = 120; [C, S] = probes_g1.kaulaField(L, 12);
            lat = -89.5:1:89.5; lon = 0.5:1:359.5;
            run = @() {shLowLevel.legendreALF(L, deg2rad(lat)), ...
                shLowLevel.shSynthesis(C, S, 3.986004415e14, 6378136.3, lat, lon), ...
                shLowLevel.synthesisPoints(C, S, 3.986004415e14, 6378136.3, lat(:), lon(1:numel(lat))', 6378136.3 * ones(numel(lat), 1))};
            a = run(); b = run();
            n0 = maxNumCompThreads(1); c = run(); maxNumCompThreads(n0);
            [Ca, ~] = shLowLevel.shAnalysisGrid(a{2}, lat, lon, L);
            n0 = maxNumCompThreads(1); clear functions; [Cc, ~] = shLowLevel.shAnalysisGrid(a{2}, lat, lon, L); maxNumCompThreads(n0); %#ok<CLFUNC>
            d = cellfun(@(x, y) max(abs(x(:) - y(:))), a, c);
            r = cellfun(@(x, y) max(abs(x(:) - y(:))), a, b);
            dA = max(abs(Ca(:) - Cc(:)));
            fprintf('[L_threadInvariance] repeat: %s | 1 vs %d threads: ALF %.2e, shSynthesis %.2e, points %.2e, analysis %.2e\n', ...
                mat2str(r), n0, d, dA);
            tc.verifyEqual(r, [0 0 0]);
            tc.verifyLessThan(max([d dA] ./ [1 1 1 1]), 1e-12);
        end

        function R_legendreALFSingleLatitudeGivesInf(tc)
            % Oracle: the double result. legendreALF has no input validation;
            % a SINGLE latitude (netCDF grids are often single) makes
            % rescalem = 1e280 * single(u) overflow to Inf. Expect finite
            % values equal to the double call (to single precision) or an
            % identified error.
            la = single(deg2rad([10 45]));
            P = []; caught = '';
            try, P = shLowLevel.legendreALF(10, la); catch e, caught = e.identifier; end
            if isempty(caught)
                Pd = shLowLevel.legendreALF(10, double(la));
                fprintf('[R_legendreALFSingleLatitudeGivesInf] non-finite entries: %d of %d\n', nnz(~isfinite(P)), numel(P));
                tc.verifyEqual(double(P), Pd, 'AbsTol', 1e-5);
            end
        end

        function R_signalVarianceKaulaOneNaNEpochPoisonsMonth(tc)
            % Oracle: a NaN (or all-zero) epoch must be excluded or refused;
            % here it makes its calendar month's [a,b] NaN AND the fallback
            % (overall median) NaN, silently.
            a = 2e-9; b = -1.2; L = 30; T = 36;
            s0 = rng; rng(13, 'twister');
            Cs = zeros(L+1, L+1, T); Ss = Cs;
            for l = 2:L
                sc = a * l^b / sqrt(2*l + 1);
                Cs(l+1, 1:l+1, :) = sc * randn(1, l+1, T); Ss(l+1, 2:l+1, :) = sc * randn(1, l, T);
            end
            rng(s0);
            Cs(:, :, 5) = NaN;                               % one gap month (May, year 1)
            ep = 2003 + ((0:T-1)' + 0.5) / 12;
            caught = ''; ab = [];
            try, ab = shLowLevel.signalVarianceKaula(Cs, Ss, ep, LRange = [5 30]); catch e, caught = e.identifier; end
            if isempty(caught)
                fprintf('[R_signalVarianceKaulaOneNaNEpochPoisonsMonth] NaN rows in ab: %d of 12\n', nnz(any(isnan(ab), 2)));
                tc.verifyTrue(all(isfinite(ab(:))), 'one NaN epoch made [a,b] NaN without an error');
            end
        end

        function R_analysisNonIntegerChunkSizeMisreported(tc)
            % Oracle: ChunkSize only partitions the sum; any positive value
            % must give the same coefficients (or be refused as non-integer).
            % ChunkSize = 0.5 yields empty chunks and a false
            % "rankDeficient" error.
            s0 = rng; rng(14, 'twister');
            n = 400; la = asind(2*rand(n,1) - 1); lo = 360*rand(n,1);
            rng(s0);
            [C0, S0] = probes_g1.kaulaField(4, 15); C0(1,1) = 1e-5;
            f = shLowLevel.synthesisPoints(C0, S0, 1, 1, la, lo, ones(n,1), Nmin = 0) ;
            [Ca, ~] = shLowLevel.shAnalysisGrid(f, la, lo, 4, Quantity = "potential", GM = 1, R = 1);
            id = '';
            try
                [Cb, ~] = shLowLevel.shAnalysisGrid(f, la, lo, 4, Quantity = "potential", GM = 1, R = 1, ChunkSize = 0.5);
            catch e
                id = e.identifier; Cb = [];
            end
            fprintf('[R_analysisNonIntegerChunkSizeMisreported] ChunkSize=0.5 -> %s\n', id);
            tc.verifyFalse(strcmp(id, 'shLowLevel:shAnalysisGrid:rankDeficient'), ...
                'a non-integer ChunkSize is reported as a rank-deficient sampling');
            if isempty(id), tc.verifyEqual(Cb, Ca, 'AbsTol', 1e-14); end
        end

        function N_signalVarianceKaulaIsDegreeRMSNotPerParameter(tc)
            % SUSPECTED (source not checked): vdkApply documents
            % sigM = a*l^b as the signal sigma PER PARAMETER and says to pass
            % "one row of signalVarianceKaula's AB"; signalVarianceKaula fits
            % the DEGREE RMS sqrt(sum_m) (its own test simulates
            % per-coefficient a*l^b/sqrt(2l+1)). Oracle: simulate the
            % per-parameter model vdkApply assumes; the estimate must return
            % b0 (to the 3% of its own test). Expected now: b0 + ~0.5.
            a = 2e-9; b = -1.8; L = 60; T = 120;
            s0 = rng; rng(16, 'twister');
            Cs = zeros(L+1, L+1, T); Ss = Cs;
            for l = 2:L
                Cs(l+1, 1:l+1, :) = a * l^b * randn(1, l+1, T);
                Ss(l+1, 2:l+1, :) = a * l^b * randn(1, l, T);
            end
            rng(s0);
            ep = 2003 + ((0:T-1)' + 0.5) / 12;
            ab = shLowLevel.signalVarianceKaula(Cs, Ss, ep);
            fprintf('[N_signalVarianceKaulaIsDegreeRMSNotPerParameter] median b = %.3f (b0 = %.2f), a/a0 = %.2f\n', ...
                median(ab(:,2)), b, median(ab(:,1)) / a);
            tc.verifyLessThan(abs(median(ab(:,2)) - b) / abs(b), 0.03);
        end
    end
end
