function names = shxTestTier(tier)
%SHXTESTTIER Name prefixes of the tests that run only when started by hand.
%
%   names = shxTestTier("realdata")
%   names = shxTestTier("speed")
%
%   DESCRIPTION
%     The test tiers of PLAN_USER_DATA_LEAN_CI (D5, approved 2026-11-29):
%       fast      every test of tests/ that is in neither list below. It
%                 runs on every pull request, reads only the excerpts
%                 committed in tests/data/excerpts, never the network or
%                 the pool, and must finish in 5 minutes or less on A8.
%       realdata  the tests that read the user's pool (<pool>/GravityField)
%                 and skip, by assumption, when their data are absent.
%       speed     the speed budgets, benchmarks and the opt-in full-size
%                 closed loop. A correctness test is never here because it
%                 is slow (CI_GUIDE D-27): the two 8j closed loops
%                 (testRegionalKalmanLgdMasconNeedsTheBackground,
%                 ...FailureModes) were, by the prefix
%                 testCorrectness/testRegionalKalmanLgdMascon, and are back
%                 in the fast tier since 12.3.2.
%     realdata and speed run only from a manual CI run (workflow input
%     'tier') or runAllTests(Tier = ...). This file is the one list;
%     .github/workflows/ci.yml and runAllTests read it. The tests are
%     function-based, which carry no TestTags, so the tier is the name.
%
%   INPUTS
%     tier  (1,1) string  "realdata" | "speed"
%
%   OUTPUTS
%     names  (1,:) string  prefixes of matlab.unittest.TestSuite names,
%                          compared with startsWith (no wildcards:
%                          HasName("x/*") matched nothing on A8)
%
%   ACCURACY
%     Not applicable: no numerical result.
%
%   See also runAllTests, startsWith
%
%   Developed by Matthias Weigelt with the help of Claude (Claude Opus 5.5),
%   2026-11-14 (as extendedTests); the three tiers 2026-11-29 (v8.0.0);
%   the 8j tests back in the fast tier 10-Dec-2026 (v12.3.2).
arguments
    tier (1,1) string {mustBeMember(tier, ["realdata", "speed"])}
end
switch tier
    case "realdata"
        names = ["testContract/testGravisChainsRealData", ...
            "testRobustness/testMasconReaderOnARealFile", ...
            "testRobustness/testUserSuppliedSINEXFiles", ...
            "testRobustness/testUserSuppliedDDKFiles", ...
            "testRobustness/testRealDDKWbdBinaryFullFile", ...
            "testRobustness/testReadGridOnTheGravISGrid", ...
            "testRobustness/testRestoreCSRGADRealData", ...
            "testScience/testPublishedTrendOnARealSeries", ...
            "testScience/testExcitationAgainstESMGFZ", ...
            "testScience/testBridgeGapsAgainstGRACE"];
    otherwise   % "speed"
        names = ["testPerformance/", ...
            "testRobustness/testRegionalClosedLoopAtFullSize"];
end
end
