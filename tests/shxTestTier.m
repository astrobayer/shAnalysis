function names = extendedTests()
%EXTENDEDTESTS Name prefixes of the tests the pull-request run leaves out.
%
%   names = extendedTests()
%
%   DESCRIPTION
%     The owner's decision of 2026-11-14: benchmarks and one-time studies run
%     apart from the unit tests. CI's pull-request run executes every test of
%     tests/ whose name starts with none of these prefixes; the manual run
%     with the workflow input 'extended' executes exactly those that do. This
%     file is the one list; .github/workflows/ci.yml reads it.
%       testPerformance/                    the speed budgets (matlab.perftest)
%       testCorrectness/testRegionalKalmanLgdMascon
%                                           the 8j closed-loop studies (64 s
%                                           and 26 s on A8, 2026-11-14)
%
%   OUTPUTS
%     names  (1,:) string  prefixes of matlab.unittest.TestSuite names,
%                          compared with startsWith (no wildcards:
%                          HasName("x/*") matched nothing on A8)
%
%   ACCURACY
%     Not applicable: no numerical result.
%
%   See also runtests, startsWith
%
%   Developed by Matthias Weigelt with the help of Claude (Claude Opus 5.5),
%   2026-11-14
names = ["testPerformance/", "testCorrectness/testRegionalKalmanLgdMascon"];
end
