function d = testDataDir()
%TESTDATADIR The folder of the committed test excerpts.
%
%   D = shLowLevel.testDataDir() returns <toolbox>/tests/data/excerpts,
%   the small excerpts of real products committed to the repository
%   (v8.0.0): cut by tests/data/make_excerpts.m, each recorded with its
%   source, licence, cut and SHA-256 in tests/data/SOURCES.json. The
%   tests that run on every change read only these files, and the demos
%   use them as samples. Nothing is downloaded and nothing is looked up
%   elsewhere: until v7.0.0 the fixtures came from a git tag into the
%   data pool, and SHX_TESTDATA_FOLDER, the TestDataFolder preference
%   and <pool>/Fixtures/shAnalysis named them; none of these is read now.
%
%   The excerpts are for tests and demos, not for science: the DDK3
%   filter among them is cut to degree 30, so readDDK("DDK3") never
%   resolves here - it reads the DDKFolder its caller names, only.
%
%   Outputs
%     d  (1 x :) char  folder path - a char row vector, unlike the
%        (1,1) string the other path functions (dataFolder, dataLocation,
%        shippedGravisFolder) return; wrap it in string() where a string
%        is needed
%
%   Example
%     f = fullfile(shLowLevel.testDataDir(), 'test_static.gfc');
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-18, 13:55 UTC; the data-folder default by Claude (Opus 5.5),
%   2026-11-28 (v6.6.0), the pool's Fixtures folder 2026-11-28 (v7.0.0);
%   the committed excerpts 2026-11-29 (v8.0.0).

d = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'tests', 'data', ...
    'excerpts');
end
