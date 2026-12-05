classdef probes_g6 < matlab.unittest.TestCase
%PROBES_G6 Reviewer g6 probes: shCoefficients / shSeries / shClimatology
%   class bodies and hand-overs. Defect probes FAIL on 9.3.1 and pass once
%   fixed; claim probes pass. Every tolerance is derived in its comment.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

properties
    rngState
    warnState
end

methods (TestMethodSetup)
    function saveState(tc)
        tc.rngState = rng; rng(1, 'twister');
        tc.warnState = warning;
        warning('off', 'shLowLevel:fitDeterministicModel:fewEpochs');
    end
end
methods (TestMethodTeardown)
    function restoreState(tc)
        rng(tc.rngState); warning(tc.warnState);
    end
end

methods (Static)
    function [C, S] = field(n, scale)
        C = tril(randn(n+1)) * scale; S = tril(randn(n+1)) * scale;
        S(:, 1) = 0;
    end
    function A = design(t, t0, P)
        tc = t(:) - t0;
        A = [ones(numel(t),1), tc, cos(2*pi*tc), sin(2*pi*tc), cos(4*pi*tc), sin(4*pi*tc)];
        for p = P, A = [A, cos(2*pi*tc/p), sin(2*pi*tc/p)]; end %#ok<AGROW>
    end
    function [ts, coef, t0, P] = modelSeries(n, T, P, noise)
        % noise-free (or noisy) deterministic series with known coefficients
        t = 2004 + (0:T-1)' / 12 + 0.04;
        t0 = 2010.3;
        nc = 6 + 2 * numel(P);
        Nc = (n+1)^2;
        coef = randn(nc, 2*Nc) * 1e-10;
        A = probes_g6.design(t, t0, P);
        X = (A * coef)' + noise * randn(2*Nc, T);
        Cs = reshape(X(1:Nc, :), n+1, n+1, T); Ss = reshape(X(Nc+1:end, :), n+1, n+1, T);
        ts = shSeries(Cs, Ss = Ss, Epochs = t);
    end
    function threw = throws(f)
        threw = false;
        try, f(); catch, threw = true; end
    end
end

methods (Test)
    % ================================================= DEFECT PROBES
    function seriesMinusCoefficientsRefusesDifferentR(tc)
        % N-g6: shSeries.minus(shCoefficients) never compares GM/R, although
        % shCoefficients.minus refuses the same pair (constantsMismatch).
        % Oracle: the class's own rule (checkPair, rel 1e-9). R .3 vs .46
        % is the ITSG-vs-EIGEN-6C4 pair; 5.3 mm EWH (effects_g6.m).
        [C, S] = probes_g6.field(6, 1e-10);
        g = shCoefficients(C, S, R = 6378136.3);
        st = shCoefficients(C, S, R = 6378136.46);
        tc.assertTrue(probes_g6.throws(@() g - st));   % the coefficient rule
        tc.verifyTrue(probes_g6.throws(@() shSeries(g) - st), ...
            'shSeries - shCoefficients accepted operands of different R');
    end

    function seriesMinusSeriesRefusesDifferentGMR(tc)
        % N-g6: series - series compares nmax and epochs only.
        [C, S] = probes_g6.field(6, 1e-10);
        a = shSeries(shCoefficients(C, S, R = 6378136.3, Epoch = 2010));
        b = shSeries(shCoefficients(C, S, R = 6378137.0, Epoch = 2010));
        tc.verifyTrue(probes_g6.throws(@() a - b));
    end

    function restoreRefusesDifferentGMR(tc)
        % N-g6: restore adds GAX to GSM with no GM/R comparison.
        [C, S] = probes_g6.field(6, 1e-10);
        a = shSeries(shCoefficients(C, S, R = 6378136.3, Epoch = 2010));
        b = shSeries(shCoefficients(C, S, R = 6378137.0, Epoch = 2010));
        tc.verifyTrue(probes_g6.throws(@() a.restore(b)));
    end

    function removeGIARefusesDifferentGMR(tc)
        % N-g6: shSeries.removeGIA and shClimatology.removeGIA subtract the
        % model's rate coefficients with no GM/R comparison.
        ts = probes_g6.modelSeries(4, 24, [], 1e-12);
        [C, S] = probes_g6.field(4, 1e-11);
        gia = shCoefficients(C, S, R = 6371000);
        tc.verifyTrue(probes_g6.throws(@() ts.removeGIA(gia)), 'shSeries.removeGIA');
        clim = ts.climatology();
        tc.verifyTrue(probes_g6.throws(@() clim.removeGIA(gia)), 'shClimatology.removeGIA');
    end

    function plusRefusesGMDifferenceOf7p5e10(tc)
        % N-g6: checkPair tolerance 1e-9*GM lets 3.986004415e14 vs
        % 3.986004418e14 (rel 7.5e-10, GRACE vs WGS84/EGM96 GM) through;
        % the exact rescale moves C00 by 7.5e-10 = 4.8 mm geoid,
        % 8.9 mm EWH (effects_g6.m). Oracle: toReference (exact).
        [C, S] = probes_g6.field(6, 1e-10); C(1,1) = 1;
        a = shCoefficients(C, S, GM = 3.986004415e14);
        b = shCoefficients(C, S, GM = 3.986004418e14);
        tc.verifyTrue(probes_g6.throws(@() a - b), ...
            'minus accepted a GM difference whose exact rescale moves C00 by 7.5e-10');
    end

    function minusRefusesTideSystemMismatch(tc)
        % N-g6: zero_tide minus tide_free is accepted and labelled zero_tide;
        % IERS 2010 eq. 6.13 offset 4.2e-9 in C20 = 0.79 m EWH / 6 cm geoid.
        [C, S] = probes_g6.field(4, 1e-10);
        z = shCoefficients(C, S, TideSystem = "zero_tide");
        f = shCoefficients(C, S, TideSystem = "tide_free");
        tc.verifyTrue(probes_g6.throws(@() z - f) || probes_g6.throws(@() z + f));
    end

    function meanModelSigmaIsNaNWithoutDegreesOfFreedom(tc)
        % N-g6: mean(Estimator="model") with T == nPar: the lane returns
        % resVar = NaN ("sigmas will be NaN") and max(NaN,0) = 0 turns it
        % into sigma = 0 exactly. Oracle: undefined residual variance -> NaN.
        ts = probes_g6.modelSeries(3, 6, [], 1e-11);
        g = ts.mean(Estimator = "model");
        tc.verifyTrue(all(isnan(g.sigmaC(:))), ...
            sprintf('sigma reported as %g instead of NaN', max(g.sigmaC(:))));
    end

    function rawStackConstructorSortsEpochs(tc)
        % R-g6: the help promises an "epoch-sorted monthly stack"; the
        % raw-stack form keeps the given order.
        [C, S] = probes_g6.field(3, 1e-10);
        ts = shSeries(cat(3, C, 2*C), Ss = cat(3, S, 2*S), Epochs = [2011; 2010]);
        tc.verifyTrue(issorted(ts.epochs));
    end

    function climatologyARSigmaIndependentOfStorageOrder(tc)
        % L-g6: the AR(1) lag-1 product is taken in STORAGE order; select
        % keeps a permuted order, so the same epochs give other sigmas.
        % Oracle: the fit is a function of the (t, x) set; tolerance
        % 1e-10 relative (LS round-off ~cond*eps = 1e-13).
        ts = probes_g6.modelSeries(3, 60, [], 1e-11);
        p = [1:2:60, 2:2:60];
        c1 = ts.climatology(ARCorrect = true);
        c2 = ts.select(p).climatology(ARCorrect = true);
        tc.verifyLessThan(max(abs(c1.coefSigma(:) - c2.coefSigma(:)) ./ c1.coefSigma(:)), 1e-10);
    end

    function coefficientFanScalesSigmasLikeSeriesFan(tc)
        % N-g6: shCoefficients.fan leaves sigmas unscaled, shSeries.fan
        % scales them by Wn*Wm (and gaussian scales them). Oracle:
        % linear filter -> sigma scales by |W|; series result.
        [C, S] = probes_g6.field(20, 1e-10);
        g = shCoefficients(C, S, SigmaC = abs(C) + 1e-12, SigmaS = abs(S) + 1e-12);
        gs = shSeries([g g]).fan(500, 700).at(1);
        gc = g.fan(500, 700);
        tc.assertEqual(gc.C, gs.C);                    % values agree bitwise
        tc.verifyEqual(gc.sigmaC, gs.sigmaC);
    end

    function emptySeriesGivesIdentifiedError(tc)
        % R-g6: shSeries(shCoefficients.empty) dies with MATLAB:badsubscript.
        try
            shSeries(shCoefficients.empty(0, 1)); id = "";
        catch e
            id = string(e.identifier);
        end
        tc.verifyTrue(startsWith(id, "shSeries:"), "identifier was " + id);
    end

    function trendBreaksRefusesNaNStacks(tc)
        % R-g6: trendBreaks has no assertClean; a NaN coefficient gives
        % F = max(NaN,0) = 0 and p = 1 ("no break") silently.
        ts = probes_g6.modelSeries(2, 40, [], 1e-11);
        Cs = ts.Cs; Cs(2, 1, 9) = NaN;
        t2 = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs);
        threw = probes_g6.throws(@() t2.trendBreaks(Breaks = 2006));
        if ~threw
            out = t2.trendBreaks(Breaks = 2006);
            threw = isnan(out.FC(2, 1)) && isnan(out.pValueC(2, 1));
        end
        tc.verifyTrue(threw, 'NaN coefficient reported as F = 0, p = 1');
    end

    function trendBreaksPValueUndefinedWithoutDOF(tc)
        % N-g6: T == 7 parameters (d2 = 0): F uses max(d2,1) and
        % betainc(0, 0, 1/2) = 0, so every coefficient is reported as a
        % break with p = 0. Oracle: no residual dof -> no test (NaN/error).
        ts = probes_g6.modelSeries(2, 7, [], 1e-11);
        threw = probes_g6.throws(@() ts.trendBreaks(Breaks = 2004.2));
        if ~threw
            out = ts.trendBreaks(Breaks = 2004.2);
            threw = all(isnan(out.pValueC(:)));
        end
        tc.verifyTrue(threw, 'p = 0 reported with zero residual degrees of freedom');
    end

    function removeGIAKeepsFiniteEpochsWhenOneEpochIsNaN(tc)
        % N-g6: T0 = mean(epochs) is NaN when one epoch is NaN (a state
        % the constructor keeps on purpose), so EVERY epoch becomes NaN.
        ts = probes_g6.modelSeries(3, 24, [], 1e-11);
        t = ts.epochs; t(24) = NaN;
        t2 = shSeries(ts.Cs, Ss = ts.Ss, Epochs = t);
        [C, S] = probes_g6.field(3, 1e-11);
        threw = probes_g6.throws(@() t2.removeGIA(shCoefficients(C, S)));
        if ~threw
            o = t2.removeGIA(shCoefficients(C, S));
            threw = all(isfinite(o.Cs(:, :, 1:23)), 'all');
        end
        tc.verifyTrue(threw, 'one NaN epoch turned all 24 epochs into NaN');
    end

    function seriesMinusSeriesCombinesSigmas(tc)
        % N-g6: series - series keeps a's sigmas (3) where
        % shCoefficients.minus gives the RSS (5). Oracle: independent
        % errors of a difference add in quadrature.
        [C, S] = probes_g6.field(3, 1e-10);
        a = shCoefficients(C, S, SigmaC = 3 + 0*C, SigmaS = 3 + 0*C, Epoch = 2010);
        b = shCoefficients(C, S, SigmaC = 4 + 0*C, SigmaS = 4 + 0*C, Epoch = 2010);
        d = shSeries(a) - shSeries(b);
        tc.verifyEqual(d.sigmaCs(:, :, 1), 5 + 0*C, 'AbsTol', 1e-14);
    end

    function arithmeticMeanEpochIsCentroidOfUsedMonths(tc)
        % N-g6: help: "the epoch centroid of the averaged months"; an
        % all-NaN month is not averaged but its epoch enters the centroid
        % (15 d shift for one month out of 36 at the end).
        ts = probes_g6.modelSeries(2, 36, [], 1e-11);
        Cs = ts.Cs; Ss = ts.Ss; Cs(:, :, 36) = NaN; Ss(:, :, 36) = NaN;
        g = shSeries(Cs, Ss = Ss, Epochs = ts.epochs).mean();
        tc.verifyEqual(g.epoch, mean(ts.epochs(1:35)), 'AbsTol', 1e-12);
    end

    function climatologyRefusesInfLikeNaN(tc)
        % R-g6: assertClean tests isnan only; an Inf passes and returns
        % NaN components for that coefficient without an error.
        ts = probes_g6.modelSeries(2, 36, [], 1e-11);
        Cs = ts.Cs; Cs(2, 1, 10) = Inf;
        t2 = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs);
        tc.verifyTrue(probes_g6.throws(@() t2.climatology()));
    end

    % ================================================= CLAIM PROBES
    function climatologyModelPlusResidualIsTheSeries(tc)
        % invariant: clim.evalAt(t_k) + resid_k == x_k for every k (with
        % Periods). Checks eval's phase/period/row conventions against the
        % lane's design. Tol 64 eps * max|x| (a 10-term sum).
        P = [161/365.25, 3.66];
        [ts, ~] = probes_g6.modelSeries(5, 80, P, 1e-11);
        [clim, res] = ts.climatology(Periods = P);
        e = 0; sc = max(abs([ts.Cs(:); ts.Ss(:)]));
        for k = [1 17 40 80]
            g = clim.evalAt(ts.epochs(k)); r = res.at(k); x = ts.at(k);
            e = max(e, max(abs([g.C(:) + r.C(:) - x.C(:); g.S(:) + r.S(:) - x.S(:)])));
        end
        tc.verifyLessThan(e, 64 * eps * sc);
    end

    function climatologyRecoversNoiseFreeModel(tc)
        % exact: noise-free data -> fitted components equal the generating
        % coefficients. Tol: 10*cond(A)*eps*max|coef| (LS perturbation).
        P = 161/365.25;
        [ts, coef, t0, P] = probes_g6.modelSeries(4, 70, P, 0);
        clim = ts.climatology(Periods = P, T0 = t0);
        n1 = 5; Nc = n1^2;
        A = probes_g6.design(ts.epochs, t0, P);
        tol = 10 * cond(A) * eps * max(abs(coef(:)));
        got = {clim.bias, clim.trend, clim.cosAnnual, clim.sinAnnual, ...
               clim.cosSemiannual, clim.sinSemiannual};
        [gc, gs] = clim.periodic(1); got = [got, {gc, gs}];
        for r = 1:8
            tc.verifyLessThan(max(abs(got{r}.C(:) - coef(r, 1:Nc)')), tol, sprintf('row %d C', r));
            tc.verifyLessThan(max(abs(got{r}.S(:) - coef(r, Nc+1:end)')), tol, sprintf('row %d S', r));
        end
    end

    function climatologyAccessorSigmasAreTheLaneRows(tc)
        % hand-over: every accessor carries coefSigma row r (bitwise),
        % incl. the label-matched semi-annual rows and periodic(k).
        P = [0.5 * 0.9, 3.66];
        ts = probes_g6.modelSeries(3, 90, P, 1e-11);
        clim = ts.climatology(Periods = P);
        X = [reshape(ts.Cs, 16, []); reshape(ts.Ss, 16, [])];
        [~, ~, ~, ~, cs] = shLowLevel.fitDeterministicModel(X, ts.epochs, ...
            T0 = mean(ts.epochs), Periods = P);
        acc = {clim.bias, clim.trend, clim.cosAnnual, clim.sinAnnual, ...
               clim.cosSemiannual, clim.sinSemiannual};
        [a7, a8] = clim.periodic(1); [a9, a10] = clim.periodic(2);
        acc = [acc, {a7, a8, a9, a10}];
        for r = 1:10
            tc.verifyEqual(acc{r}.sigmaC(:)', cs(r, 1:16), sprintf('row %d', r));
            tc.verifyEqual(acc{r}.sigmaS(:)', cs(r, 17:end), sprintf('row %d S', r));
        end
    end

    function amplitudeMapMatchesAnalyticAmplitudeAndPhase(tc)
        % analytic: cos = a F, sin = b F  ->  A = hypot(a,b)|f|,
        % phase = atan2(b,a) where f>0 (atan2(-b,-a) where f<0), f the
        % 'none' synthesis of F. Tol 1e3 eps relative (two syntheses).
        n = 6; [C, S] = probes_g6.field(n, 1); a = 0.3; b = -0.7;
        Nc = (n+1)^2; coef = zeros(6, 2*Nc);
        coef(3, :) = a * [C(:); S(:)]'; coef(4, :) = b * [C(:); S(:)]';
        ts = shSeries(repmat(C, 1, 1, 8), Ss = repmat(S, 1, 1, 8), Epochs = 2000 + (1:8)');
        clim = shClimatology.fromCoef(coef, 2005, ts);
        lat = -80:20:80; lon = 5:40:355;
        [A, ~, ~, ph] = clim.amplitudeMap("annual", lat, lon, Quantity = "none");
        F = shCoefficients(C, S).synthesis(lat, lon, Quantity = "none");
        Aref = hypot(a, b) * abs(F);
        phRef = atan2(b * sign(F), a * sign(F));
        tc.verifyLessThan(max(abs(A(:) - Aref(:))) / max(Aref(:)), 1e3 * eps);
        tc.verifyLessThan(max(abs(angle(exp(1i*(ph(:) - phRef(:)))))), 1e-12);
    end

    function meanModelIsTheExactWindowIntegral(tc)
        % exact: noise-free model, window not a whole number of years and
        % with a gap; oracle = adaptive quadrature of the KNOWN model
        % (integral, AbsTol 1e-22 on 1e-10 values). Tol 1e-9 relative.
        P = 0.37;
        [ts, coef] = probes_g6.modelSeries(2, 120, P, 0);
        ts = ts.select(~(ts.epochs > 2007.2 & ts.epochs < 2007.9));
        rg = [2005.13 2011.61];
        g = ts.mean(Range = rg, Estimator = "model", Periods = P);
        f = @(t) probes_g6.design(t, 2010.3, P) * coef;   % T x 2Nc
        ref = integral(@(t) f(t), rg(1), rg(2), 'ArrayValued', true, ...
            'AbsTol', 1e-22, 'RelTol', 1e-13) / diff(rg);
        got = [g.C(:); g.S(:)]';
        tc.verifyLessThan(max(abs(got - ref)) / max(abs(ref)), 1e-9);
    end

    function meanArithmeticSigmaUsesValidCount(tc)
        % claim v3.29.0: sigma = std / sqrt(#valid) per coefficient.
        ts = probes_g6.modelSeries(2, 10, [], 1e-11);
        Cs = ts.Cs; Cs(2, 1, [3 7]) = NaN;
        t2 = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs);
        g = t2.mean();
        v = squeeze(Cs(2, 1, :)); v = v(~isnan(v));
        tc.verifyEqual(g.sigmaC(2, 1), std(v) / sqrt(8), 'RelTol', 1e-14);
        tc.verifyEqual(g.C(2, 1), mean(v), 'RelTol', 1e-14);
    end

    function seriesFiltersEqualCoefficientFiltersBitwise(tc)
        % hand-over: the series methods give bitwise what the coefficient
        % methods (and their lanes) give epoch by epoch.
        [C, S] = probes_g6.field(30, 1e-10);
        g = shCoefficients(C, S, SigmaC = abs(C) + 1e-12, SigmaS = abs(S) + 1e-12, Epoch = 2010);
        ts = shSeries([g g]);
        a = ts.gaussian(300).at(1); b = g.gaussian(300);
        tc.verifyEqual([a.C a.S a.sigmaC a.sigmaS], [b.C b.S b.sigmaC b.sigmaS]);
        a = ts.destripe(MinOrder = 6, PolyOrder = 3).at(1); b = g.destripe(MinOrder = 6, PolyOrder = 3);
        tc.verifyEqual([a.C a.S], [b.C b.S]);
        [Cl, Sl] = shLowLevel.shFanFilter(C, S, 400, 600, R = g.R);
        a = ts.fan(400, 600).at(1);
        tc.verifyEqual([a.C a.S], [Cl Sl]);
    end

    function toReferenceMatchesExactRescale(tc)
        % exact: C'_nm = C_nm (GM/GM2)(R/R2)^n, sigmas identically.
        % Tol 8 eps relative (one pow + two products).
        n = 40; [C, S] = probes_g6.field(n, 1e-8);
        g = shCoefficients(C, S, SigmaC = abs(C), SigmaS = abs(S));
        GM2 = 3.986004418e14; R2 = 6378137;
        h = g.toReference(GM = GM2, R = R2);
        f = (g.GM / GM2) * (g.R / R2) .^ (0:n)';
        tc.verifyEqual(h.C, C .* f, 'RelTol', 8 * eps);
        tc.verifyEqual(h.sigmaS, abs(S) .* f, 'RelTol', 8 * eps);
        tc.verifyEqual([h.GM h.R], [GM2 R2]);
    end

    function plusMinusSigmaAndEpochRules(tc)
        [C, S] = probes_g6.field(4, 1e-10);
        a = shCoefficients(C, S, SigmaC = 3 + 0*C, SigmaS = 3 + 0*S, Epoch = 2010.1);
        b = shCoefficients(C, S, SigmaC = 4 + 0*C, SigmaS = 4 + 0*S, Epoch = 2010.11);
        s = a + b; d = a - b;
        tc.verifyEqual(s.sigmaC, 5 + 0*C, 'AbsTol', 1e-15);
        tc.verifyEqual(d.C, 0*C); tc.verifyTrue(isnan(d.epoch));
        c = shCoefficients(C, S, Epoch = 2010.2);
        tc.verifyError(@() a + c, 'shCoefficients:operands:epochMismatch');
    end

    function removeAliasRemovesExactHarmonicWithOffset(tc)
        % exact: noise-free seasonal + trend + S2 alias with the 100 deg
        % offset from 2018.0; after removal exactly the alias-free part.
        % Tol 1e-9 relative (cond of the 8-column design ~1e2..1e3).
        t = [2003.04 + (0:160)'/12; 2018.45 + (0:70)'/12];
        P = 161/365.25; n = 2; Nc = (n+1)^2;
        c = randn(8, 2*Nc) * 1e-10;
        a = 2*pi*t/P + deg2rad(100)*(t >= 2018);
        Abase = [ones(numel(t),1), t - mean(t), cos(2*pi*t), sin(2*pi*t), cos(4*pi*t), sin(4*pi*t)];
        X = ([Abase, cos(a), sin(a)] * c)';
        Y = (Abase * c(1:6, :))';
        ts = shSeries(reshape(X(1:Nc,:), n+1, n+1, []), Ss = reshape(X(Nc+1:end,:), n+1, n+1, []), Epochs = t);
        out = ts.removeAlias();
        got = [reshape(out.Cs, Nc, []); reshape(out.Ss, Nc, [])];
        tc.verifyLessThan(max(abs(got(:) - Y(:))) / max(abs(Y(:))), 1e-9);
    end

    function trendBreaksPValueIsTheFTail(tc)
        % independent: p = int_F^inf f_{K,d2}(x) dx by quadrature of the
        % F density (gammaln form), versus the class's betainc expression.
        ts = probes_g6.modelSeries(2, 60, [], 1e-11);
        out = ts.trendBreaks(Breaks = 2007);
        K = 1; d2 = 60 - 7;
        fpdf = @(x) exp(gammaln((K+d2)/2) - gammaln(K/2) - gammaln(d2/2) ...
            + (K/2)*log(K/d2) + (K/2 - 1)*log(x) - ((K+d2)/2)*log(1 + K*x/d2));
        for idx = [5 7 9]
            F = out.FC(idx);
            pRef = integral(fpdf, F, Inf, 'AbsTol', 1e-14, 'RelTol', 1e-10);
            tc.verifyEqual(out.pValueC(idx), pRef, 'RelTol', 1e-7, 'AbsTol', 1e-12);
        end
    end

    function trendBreaksRecoversNoiseFreeHinge(tc)
        % exact: x = model + h*max(0, t - tb): hinge = h, trend1 = trend.
        [ts, coef, t0] = probes_g6.modelSeries(2, 80, [], 0);
        h = randn(1, 18) * 1e-11; tb = 2007.5;
        X = [reshape(ts.Cs, 9, []); reshape(ts.Ss, 9, [])] + h' * max(0, ts.epochs' - tb);
        t2 = shSeries(reshape(X(1:9,:), 3, 3, []), Ss = reshape(X(10:end,:), 3, 3, []), Epochs = ts.epochs);
        out = t2.trendBreaks(Breaks = tb, T0 = t0);
        tc.verifyEqual(out.hingeC(:)', h(1:9), 'AbsTol', 1e-20);
        tc.verifyEqual(out.trend1C(:)', coef(2, 1:9), 'AbsTol', 1e-20);
    end

    function removeGIASubtractsRateTimesDtWithSigma(tc)
        ts = probes_g6.modelSeries(3, 12, [], 1e-11);
        [C, S] = probes_g6.field(3, 1e-11);
        gia = shCoefficients(C, S, SigmaC = abs(C)/10, SigmaS = abs(S)/10);
        [out, info] = ts.removeGIA(gia, T0 = 2004.5);
        k = 7; dt = ts.epochs(k) - 2004.5;
        tc.verifyEqual(out.Cs(:,:,k), ts.Cs(:,:,k) - C*dt, 'AbsTol', 1e-25);
        tc.verifyEqual(out.sigmaCs(:,:,k), abs(C)/10*abs(dt), 'RelTol', 1e-14);
        tc.verifyTrue(info.propagated && info.sigmaWasEmpty);
    end

    function seriesApplyTN14MatchesTableNearestEpoch(tc)
        [C, S] = probes_g6.field(4, 1e-10);
        g1 = shCoefficients(C, S, Epoch = 2010.04); g2 = shCoefficients(C, S, Epoch = 2010.13);
        tn = struct('epoch', [2010.042; 2010.125], 'C20', [-4.841e-4; -4.842e-4], ...
            'sigmaC20', [1e-11; 2e-11], 'C30', [NaN; 9.5e-7], 'sigmaC30', [NaN; 3e-11]);
        out = shSeries([g1 g2]).applyTN14(tn);
        tc.verifyEqual(squeeze(out.Cs(3,1,:)), tn.C20);
        tc.verifyEqual(squeeze(out.Cs(4,1,:)), [C(4,1); 9.5e-7]);
        tc.verifyEqual(squeeze(out.sigmaCs(3,1,:)), tn.sigmaC20);
    end
end
end
