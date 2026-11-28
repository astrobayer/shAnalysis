function d = testDataDir()
%TESTDATADIR Resolve the sample/fixture data folder (relocatable).
%
%   D = shLowLevel.testDataDir() returns, in order of precedence:
%     1. getenv('SHX_TESTDATA_FOLDER')          if set and a folder
%     2. getpref('shAnalysis','TestDataFolder') if set and a folder
%     3. <pool>/Fixtures/shAnalysis             if it exists (v7.0.0, the
%        data-pool convention; setup_shAnalysis(Fixtures = true), the
%        default, fills it from the fixture tag)
%     4. <shLowLevel.dataFolder>/test_data     if it exists - the 6.6.0
%        default, read for one release (steps 1-4 are
%        shLowLevel.dataLocation("TestDataFolder", MustExist = true))
%     5. <toolbox>/tests/test_data              the fallback location,
%        read for one release; it is NOT tracked in the repository - CI
%        checks the fixtures out of the fixtures tag into it, and a plain
%        clone has none
%   Same contract as tests/shxTestDataDir (which the test suites use);
%   this packaged twin exists because TOOLBOX code also consults the
%   fixture folder - readDDK's "DDK<n>" name form and the demos - and
%   must not depend on the tests folder being on the path. The v3.25
%   relocation missed exactly that: with the fixtures moved to a data
%   drive, readDDK("DDK3") failed on the acceptance machine while all
%   suite-internal paths worked (caught by the 2026-08-18 acceptance
%   run, testDataFolderAndDDKNames).
%
%   Outputs
%     d  (1 x :) char  folder path (existence NOT enforced for the
%        fallback - callers keep their own diagnostics)
%
%   Example
%     W = shLowLevel.readDDK("DDK3");   % <dataFolder>/DDK, then here
%     f = fullfile(shLowLevel.testDataDir(), 'test_static.gfc');
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-18, 13:55 UTC; the data-folder default by Claude (Opus 5.5),
%   2026-11-28 (v6.6.0), the pool's Fixtures folder 2026-11-28 (v7.0.0).

d = char(shLowLevel.dataLocation("TestDataFolder", MustExist = true));
if ~isempty(d)
    return
end
d = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'tests', 'test_data');
end
