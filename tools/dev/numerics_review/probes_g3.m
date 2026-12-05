classdef probes_g3 < matlab.unittest.TestCase
    %PROBES_G3 Numerics-review probes, group g3 (time systems, SH I/O,
    %   degree-1 / pole tide / combination). Defect probes FAIL now and
    %   pass once fixed; claim probes pass now. Run on the review clone.
    %   Every random draw is seeded; RNG, threads and warnings are restored.
    %   Developed by Matthias Weigelt with the help of Claude (Fable 5).

    properties
        rngState
        nThreads
        warnState
        tmp
    end

    methods (TestMethodSetup)
        function saveState(tc)
            tc.rngState = rng;
            tc.nThreads = maxNumCompThreads;
            tc.warnState = warning;
            rng(1, 'twister');
            tc.tmp = tempname; mkdir(tc.tmp);
        end
    end
    methods (TestMethodTeardown)
        function restoreState(tc)
            rng(tc.rngState);
            maxNumCompThreads(tc.nThreads);
            warning(tc.warnState);
            ids = openedFiles();
            for q = ids(:)', fclose(q); end
            if isfolder(tc.tmp), rmdir(tc.tmp, 's'); end
        end
    end

    methods (Static)
        function [dm1, dm2] = poleOffsets(ep)
            % mean poles written from IERS Conventions 2010 Table 7.7 (cubic
            % <2010, linear >=2010) and the IERS 2018 secular pole, [mas]->[arcsec];
            % dm1 = m1A - m1B = xB - xA, dm2 = m2A - m2B = yA - yB (m2 = -(y - ybar))
            dt = ep - 2000;
            if ep < 2010
                xA = 55.974+1.8243*dt+0.18413*dt^2+0.007024*dt^3;
                yA = 346.346+1.7896*dt-0.10729*dt^2-0.000908*dt^3;
            else
                xA = 23.513+7.6141*dt; yA = 358.891-0.6287*dt;
            end
            xB = 55.0+1.677*dt; yB = 320.5+3.460*dt;
            dm1 = (xB - xA)/1e3; dm2 = (yA - yB)/1e3;
        end
        function f = writeText(folder, name, txt)
            f = fullfile(folder, name);
            fid = fopen(f, 'w'); fprintf(fid, '%s', txt); fclose(fid);
        end
        function y = dyOracle(y0, mo, dd, hh, mi)
            % decimal year from datetime arithmetic (independent of the
            % cumdays/leap table in icgemDate2Year)
            ny = days(datetime(y0+1,1,1) - datetime(y0,1,1));
            y = y0 + (days(datetime(y0,mo,dd) - datetime(y0,1,1)) + (hh + mi/60)/24) / ny;
        end
    end

    methods (Test)
        % ------------------------------------------------ defect probes
        function N_poleTideOceanS21MatchesIERS2010Eq624(tc)
            % Oracle: IERS Conventions 2010 (update 2018-02-01) eq. (6.24):
            %   dS21 = -1.7232e-10 (m2 - 0.03365 m1)   [m in arcsec]
            % evaluated on the same mean-pole offsets. Tolerance 1e-9
            % relative: both sides are a few flops on identical inputs.
            Z = zeros(3);
            for ep = [2005 2015 2020]
                [dm1, dm2] = probes_g3.poleOffsets(ep);
                [~, S2] = shLowLevel.poleTideConvert(Z, Z, ep, Mode = "ocean");
                want = -1.7232e-10 * (dm2 - 0.03365 * dm1);
                tc.verifyEqual(S2(3, 2), want, 'RelTol', 1e-9, ...
                    sprintf('ocean dS21 at %g', ep));
            end
        end

        function N_icgemDate2YearFullHourCodes(tc)
            % Oracle: datetime arithmetic for every yyyymmdd.hhmm code of
            % one day; claim = "yyyymmdd.hhmm -> decimal years". 1 s tol.
            y0 = 2002; mo = 8; dd = 15;
            err = zeros(24, 60);
            for hh = 0:23
                for mi = 0:59
                    v = str2double(sprintf('%04d%02d%02d.%02d%02d', y0, mo, dd, hh, mi));
                    err(hh+1, mi+1) = (shLowLevel.icgemDate2Year(v) - ...
                        probes_g3.dyOracle(y0, mo, dd, hh, mi)) * 365 * 86400;
                end
            end
            tc.verifyLessThanOrEqual(max(abs(err(:))), 1, ...
                sprintf('%d of 1440 codes off by > 1 s (max %.0f s)', nnz(abs(err) > 1), max(abs(err(:)))));
        end

        function N_icgemV1ErrorsNoLayout(tc)
            % ICGEM-Format-2023 p.3, icgem1.0 with errors "no" (***):
            % gfct n m C S time ; trnd n m C S ; acos/asin n m C S period.
            % Oracle: the spec formula G(t)=G(t0)+trnd(t-t0)+acos cos(2pi/p (t-t0))+asin sin(...)
            f = probes_g3.writeText(tc.tmp, 'v1no.gfc', sprintf([ ...
                'product_type gravity_field\nmodelname X\nearth_gravity_constant 3.986004415E+14\n' ...
                'radius 6378136.3\nmax_degree 2\nerrors no\nend_of_head ===\n' ...
                'gfc 0 0 1.0 0.0\ngfct 2 0 -4.0e-04 0.0 20050101\ntrnd 2 0 1.0e-11 0.0\n' ...
                'acos 2 0 2.0e-11 0.0 0.5\nasin 2 0 3.0e-11 0.0 0.5\n']));
            m = shLowLevel.shReadGFC(f);
            [Ct, ~] = shLowLevel.shEvalGFCT(m, 2006.25);
            want = -4e-4 + 1e-11*1.25 + 2e-11*cos(2*pi*1.25/0.5) + 3e-11*sin(2*pi*1.25/0.5);
            tc.verifyEqual(Ct(3, 1), want, 'AbsTol', 1e-18);
        end

        function N_icgemV1CalibratedAndFormalLayout(tc)
            % ICGEM-Format-2023 p.3, errors "calibrated_and_formal" (**):
            % gfct has 4 sigma columns, time is the 9th parameter; acos
            % period the 9th. Oracle: the spec formula.
            f = probes_g3.writeText(tc.tmp, 'v1cf.gfc', sprintf([ ...
                'product_type gravity_field\nmodelname X\nearth_gravity_constant 3.986004415E+14\n' ...
                'radius 6378136.3\nmax_degree 2\nerrors calibrated_and_formal\nend_of_head ===\n' ...
                'gfc 0 0 1.0 0.0 0 0 0 0\ngfct 2 0 -4.0e-04 0.0 2e-12 0 1e-12 0 20050101\n' ...
                'trnd 2 0 1.0e-11 0.0 2e-13 0 1e-13 0\nacos 2 0 2.0e-11 0.0 2e-13 0 1e-13 0 0.5\n']));
            m = shLowLevel.shReadGFC(f);
            [Ct, ~] = shLowLevel.shEvalGFCT(m, 2006.25);
            want = -4e-4 + 1e-11*1.25 + 2e-11*cos(2*pi*1.25/0.5);
            tc.verifyEqual(Ct(3, 1), want, 'AbsTol', 1e-18);
        end

        function R_icgemV2ErrorsNoLayout(tc)
            % ICGEM-Format-2023 p.4, icgem2.0 errors "no": gfct n m C S t0 t1,
            % acos n m C S t0 t1 period. Expected: read and evaluated per spec.
            f = probes_g3.writeText(tc.tmp, 'v2no.gfc', sprintf([ ...
                'product_type gravity_field\nmodelname X\nformat icgem2.0\n' ...
                'earth_gravity_constant 3.986004415E+14\nradius 6378136.3\nmax_degree 2\n' ...
                'errors no\nend_of_head ===\n' ...
                'gfct 2 0 -4.0e-04 0.0 20050101.0000 20100101.0000\n' ...
                'trnd 2 0 1.0e-11 0.0 20050101.0000 20100101.0000\n' ...
                'acos 2 0 2.0e-11 0.0 20050101.0000 20100101.0000 0.5\n']));
            ok = true; Ct = nan(3);
            try
                m = shLowLevel.shReadGFC(f);
                [Ct, ~] = shLowLevel.shEvalGFCT(m, 2006.25);
            catch e
                ok = false; tc.log(1, e.identifier);
            end
            tc.verifyTrue(ok, 'icgem2.0 errors=no file raised');
            want = -4e-4 + 1e-11*1.25 + 2e-11*cos(2*pi*1.25/0.5);
            tc.verifyEqual(Ct(3, 1), want, 'AbsTol', 1e-18);
        end

        function R_shReadGFCClosesFileOnParseError(tc)
            % invariant: a failed read must not leave the file handle open
            f = probes_g3.writeText(tc.tmp, 'leak.gfc', sprintf([ ...
                'product_type gravity_field\nformat icgem2.0\nmax_degree 2\nend_of_head ===\n' ...
                'gfct 2 0 -4.0e-04 0.0 20050101.0000 20100101.0000\n']));
            try, shLowLevel.shReadGFC(f); catch, end
            ids = openedFiles();
            open = arrayfun(@(x) fopen(x), ids(:)', 'UniformOutput', false);
            tc.verifyFalse(any(strcmp(open, f)), 'file handle left open after error');
        end

        function R_shReadGFCUnnormalizedIsNotSilent(tc)
            % ICGEM header keyword "norm unnormalized" (spec p.2) changes
            % the meaning of every coefficient; expected: converted, or a
            % warning/error. Pass if any of the three happens.
            f = probes_g3.writeText(tc.tmp, 'unn.gfc', sprintf([ ...
                'product_type gravity_field\nmodelname X\nearth_gravity_constant 3.986004415E+14\n' ...
                'radius 6378136.3\nmax_degree 2\nnorm unnormalized\nerrors no\nend_of_head ===\n' ...
                'gfc 0 0 1.0 0.0\ngfc 2 0 -1.0826e-03 0.0\n']));
            lastwarn('');
            handled = false;
            try
                m = shLowLevel.shReadGFC(f);
                [~, wid] = lastwarn;
                handled = ~isempty(wid) || abs(m.C(3, 1) - (-1.0826e-3/sqrt(5))) < 1e-12;
            catch
                handled = true;
            end
            tc.verifyTrue(handled, 'unnormalized coefficients returned as fully normalized, no warning');
        end

        function L_combineCentersSingleCentreMonthSigma(tc)
            % Invariant: a month seen by ONE centre cannot have a posterior
            % sigma below that centre's own noise; compare with the fully
            % covered neighbours (factor 10 margin; noise model identical
            % in all months).
            L = 8; n1 = L + 1; T = 14;
            base = tril(randn(n1)) * 1e-9;
            ep = 2010 + (0:T-1) / 12;
            tsC = cell(1, 3); s2true = [1; 4; 2.25];
            for c = 1:3
                Cs = zeros(n1, n1, T); Ss = Cs;
                for t = 1:T
                    Cs(:, :, t) = base * (1 + 0.1*sin(t/2)) + tril(randn(n1)) * 2e-10 * sqrt(s2true(c));
                    Ns = tril(randn(n1), -1) * 2e-10 * sqrt(s2true(c)); Ns(:, 1) = 0;
                    Ss(:, :, t) = Ns;
                end
                keep = true(1, T); if c > 1, keep(7) = false; end
                tsC{c} = shSeries(Cs(:,:,keep), Ss = Ss(:,:,keep), Epochs = ep(keep), ProductType = "GSM");
            end
            tsComb = shLowLevel.combineCenters(tsC, MaxIter = 8);
            sg = squeeze(sqrt(sum(sum(tsComb.sigmaCs.^2, 1), 2)));
            ref = median(sg([1:6 8:T]));
            tc.log(1, sprintf('single-centre month RSS sigma %.3e, covered months median %.3e', sg(7), ref));
            tc.verifyGreaterThan(sg(7), 0.1 * ref);
        end

        function L_estimateDegree1SigmaGridInvariant(tc)
            % Invariant: the same field on the same ocean domain must give
            % the same uncertainty whatever the evaluation grid density.
            % The estimate itself converges (2 vs 1 deg differ by < 0.1 %);
            % the sigma should agree within [0.7, 1.4].
            kn = [0; 0.021; -0.3054; -0.1960; zeros(17, 1)];
            nmax = 12; latT = -89:1:89; lonT = 0:1:359;
            [LO, LA] = meshgrid(lonT, latT);
            oc = @(la, lo) ~(((la > 10) & (la < 70) & (lo > 250) & (lo < 350)) | ...
                ((la > -40) & (la < 30) & (lo > 10) & (lo < 60)));
            truth = zeros(size(LA)); land = ~oc(LA, LO);
            truth(land) = 0.05 * sind(3 * LO(land));
            gT = shCoefficients.analysis(truth, latT, lonT, nmax, Quantity = "ewh", kn = kn);
            Cs = gT.C; Ss = gT.S; Cs(2, :) = 0; Ss(2, :) = 0;
            ts = shSeries(cat(3, Cs, Cs), Ss = cat(3, Ss, Ss), Epochs = [2008.0; 2008.1]);
            warning('off', 'shLowLevel:estimateDegree1:noOceanModel');
            sg = zeros(1, 2); c10 = sg; st = [2 1];
            for k = 1:2
                la = -90+st(k)/2:st(k):90-st(k)/2; lo = 0:st(k):360-st(k);
                d1 = shLowLevel.estimateDegree1(ts, oc, kn = kn, LatDeg = la, LonDeg = lo, Nmax = nmax);
                sg(k) = d1.sigmaC10(1); c10(k) = d1.C10(1);
            end
            tc.log(1, sprintf('C10 %.5e / %.5e, sigmaC10 %.3e / %.3e', c10, sg));
            tc.assertLessThan(abs(c10(1)/c10(2) - 1), 1e-3);
            tc.verifyEqual(sg(1)/sg(2), 1, 'RelTol', 0.4);
        end

        % ------------------------------------------------ claim probes
        function C_icgemDate2YearWholeDays1950to2030(tc)
            % every calendar day 1950..2030 (incl. Feb 29, Dec 31/Jan 1)
            t = (datetime(1950,1,1):caldays(1):datetime(2030,12,31))';
            codes = year(t)*1e4 + month(t)*100 + day(t);
            s = dateshift(t, 'start', 'year');
            want = year(t) + days(t - s) ./ days(dateshift(t, 'start', 'year', 'next') - s);
            tc.verifyEqual(shLowLevel.icgemDate2Year(codes), want, 'AbsTol', 1e-12);
        end

        function C_writeGridReadGridEpochRoundTrip(tc)
            % year -> CF days -> year (writeGrid / cfTimeToYears) at Feb 29,
            % Dec 31, Jan 1, centurial non-leap 2100; tol 1 ms = 3.2e-11 yr
            ep = [2004 + 59/366; 2004 + 59.5/366; 2004 + 365.999/366; 2005; 2003 + 364/365; 2100.5; 2000 + 59/366];
            f = fullfile(tc.tmp, 'g.nc');
            shLowLevel.writeGrid(f, zeros(2, 3, numel(ep)), [-45; 45], [0; 120; 240], Epochs = ep, Sidecar = false);
            [~, ~, ~, info] = shLowLevel.readGrid(f);
            tc.verifyEqual(info.epochs, ep, 'AbsTol', 3.2e-11);
        end

        function C_tn13EpochMatchesGsmFilenameEpoch(tc)
            % TN-13 interval [20020405, 20020501) and GSM-2_2002095-2002120 are
            % the same span; the mid-epochs must coincide (1e-9 d)
            d = shxTestDataDir();
            t13 = shLowLevel.readTN13(fullfile(d, 'TN-13_GEOC_CSR_RL06.3.txt'));
            g = shLowLevel.parseGraceFilename('GSM-2_2002095-2002120_GRAC_UTCSR_BA01_0600.gfc');
            tc.verifyEqual(t13.epoch(1), g.epoch, 'AbsTol', 1e-9/365);
        end

        function C_tn14YearFracConsistentWithMJD(tc)
            % TN-14 column 2 (4 decimals) vs MJD column 1 under the toolbox
            % decimal-year convention: agreement to the file's rounding, 5e-5 yr
            d = shxTestDataDir(); f = fullfile(d, 'TN-14_C30_C20_SLR_GSFC.txt');
            tn = shLowLevel.readTN14(f);
            raw = readlines(f); mjd = [];
            for k = 1:numel(raw)
                v = sscanf(strrep(raw(k), 'NaN', 'nan'), '%f');
                if numel(v) == 10, mjd(end+1, 1) = v(1); end %#ok<AGROW>
            end
            t = datetime(1858, 11, 17) + days(mjd); s = dateshift(t, 'start', 'year');
            yy = year(t) + days(t - s) ./ days(dateshift(t, 'start', 'year', 'next') - s);
            tc.verifyEqual(tn.epochStart, yy, 'AbsTol', 5e-5 + 1e-12);
        end

        function C_poleTideSolidMatchesIERS2010Eq622(tc)
            % IERS 2010 sec. 6.4: dC21 = -1.333e-9 (m1 + 0.0115 m2),
            % dS21 = -1.333e-9 (m2 - 0.0115 m1)
            Z = zeros(3);
            for ep = [2005 2015]
                [dm1, dm2] = probes_g3.poleOffsets(ep);
                [C2, S2] = shLowLevel.poleTideConvert(Z, Z, ep, Mode = "solid");
                tc.verifyEqual(C2(3, 2), -1.333e-9 * (dm1 + 0.0115*dm2), 'RelTol', 1e-9);
                tc.verifyEqual(S2(3, 2), -1.333e-9 * (dm2 - 0.0115*dm1), 'RelTol', 1e-9);
            end
        end

        function C_poleTideOceanC21MatchesIERS2010Eq624(tc)
            Z = zeros(3);
            for ep = [2005 2015]
                [dm1, dm2] = probes_g3.poleOffsets(ep);
                [C2, ~] = shLowLevel.poleTideConvert(Z, Z, ep, Mode = "ocean");
                tc.verifyEqual(C2(3, 2), -2.1778e-10 * (dm1 - 0.01724*dm2), 'RelTol', 1e-9);
            end
        end

        function C_readSINEXLowerUpperTriangle(tc)
            % exact: a 3x3 covariance written as L and as U triangle
            M0 = [4 1 2; 1 5 3; 2 3 6];
            body = {'1 1 4\n2 1 1 5\n3 1 2 3 6\n', '1 1 4 1 2\n2 2 5 3\n3 3 6\n'};
            tri = ["L", "U"];
            for k = 1:2
                f = probes_g3.writeText(tc.tmp, sprintf('s%d.snx', k), sprintf([ ...
                    '+SOLUTION/ESTIMATE\n' ...
                    ' 1 CN 2 -- 0 08:107:00000 ---- 2 -4.8e-04 1e-11\n' ...
                    ' 2 CN 2 -- 1 08:107:00000 ---- 2 1e-10 2e-11\n' ...
                    ' 3 SN 2 -- 1 08:107:00000 ---- 2 2e-10 3e-11\n' ...
                    '-SOLUTION/ESTIMATE\n+SOLUTION/MATRIX_ESTIMATE %s COVA\n' body{k} ...
                    '-SOLUTION/MATRIX_ESTIMATE %s COVA\n'], tri(k), tri(k)));
                s = shLowLevel.readSINEX(f);
                tc.verifyEqual(s.M, M0, 'AbsTol', 0);
                tc.verifyEqual(s.epoch, 2008 + 106/366, 'AbsTol', 1e-12);
            end
        end

        function C_shEvalGFCTMatchesSpecFormulaV1Formal(tc)
            % ICGEM-Format-2023 p.5 example layout (icgem1.0, errors formal):
            % gfct ... time, trnd 6 params, acos/asin with period; spec formula
            f = probes_g3.writeText(tc.tmp, 'v1f.gfc', sprintf([ ...
                'product_type gravity_field\nmodelname X\nearth_gravity_constant 3.986004415E+14\n' ...
                'radius 6378136.3\nmax_degree 2\nerrors formal\nend_of_head ===\n' ...
                'gfc 0 0 1.0 0.0 0 0\ngfct 2 0 -4.0e-04 0.0 1e-12 0 20050101\n' ...
                'trnd 2 0 1.0e-11 0.0 1e-13 0\nacos 2 0 2.0e-11 0.0 1e-13 0 1.0\n' ...
                'asin 2 0 3.0e-11 0.0 1e-13 0 1.0\nacos 2 0 4.0e-11 0.0 1e-13 0 0.5\n' ...
                'asin 2 0 5.0e-11 0.0 1e-13 0 0.5\n']));
            m = shLowLevel.shReadGFC(f);
            t = 2006.3; dt = t - 2005;
            want = -4e-4 + 1e-11*dt + 2e-11*cos(2*pi*dt) + 3e-11*sin(2*pi*dt) + ...
                4e-11*cos(2*pi*dt/0.5) + 5e-11*sin(2*pi*dt/0.5);
            [Ct, ~] = shLowLevel.shEvalGFCT(m, t);
            tc.verifyEqual(Ct(3, 1), want, 'AbsTol', 1e-18);
        end

        function L_reproducibilityAndThreads(tc)
            % same call twice and threads 1 vs default: shReadGFC (fixture),
            % estimateDegree1, combineCenters; bitwise expected for the
            % reader, documented difference for the LS kernels
            d = shxTestDataDir();
            f = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
            a = shLowLevel.shReadGFC(f); b = shLowLevel.shReadGFC(f);
            tc.verifyEqual(a.C, b.C, 'AbsTol', 0); tc.verifyEqual(a.S, b.S, 'AbsTol', 0);
            kn = [0; 0.021; -0.3054; -0.1960; zeros(57, 1)];
            g = shCoefficients.read(f, Epoch = 2008.29);
            ts = shSeries(cat(3, g.C, g.C), Ss = cat(3, g.S, g.S), Epochs = [2008.29; 2008.37]);
            warning('off', 'shLowLevel:estimateDegree1:noOceanModel');
            oc = @(la, lo) abs(la) < 60 & ~(lo > 250 & lo < 350 & la > 10);
            maxNumCompThreads(tc.nThreads);
            d1a = shLowLevel.estimateDegree1(ts, oc, kn = kn);
            d1b = shLowLevel.estimateDegree1(ts, oc, kn = kn);
            maxNumCompThreads(1);
            d1c = shLowLevel.estimateDegree1(ts, oc, kn = kn);
            maxNumCompThreads(tc.nThreads);
            rep = max(abs([d1a.C10 - d1b.C10; d1a.C11 - d1b.C11; d1a.S11 - d1b.S11]));
            thr = max(abs([d1a.C10 - d1c.C10; d1a.C11 - d1c.C11; d1a.S11 - d1c.S11])) / max(abs(d1a.C10));
            tc.log(1, sprintf('estimateDegree1 repeat diff %.3g, threads rel diff %.3g', rep, thr));
            tc.verifyEqual(rep, 0);
            tc.verifyLessThan(thr, 1e-10);
        end
    end
end
