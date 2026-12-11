function tf = shxWritesSharedState(file, procedures)
%SHXWRITESSHAREDSTATE Which tests of a file write what every worker shares.
%
%   tf = shxWritesSharedState(file, procedures)
%
%   DESCRIPTION
%     runTest_shAnalysis runs the fast and realdata tiers on a pool of worker
%     processes (12.3.2). The workers of one machine share one MATLAB
%     preference folder and one saved path: a test that writes either
%     (setpref, rmpref, addpref, savepath) changes what a test on another
%     worker reads at that moment, and a read of matlabprefs.mat while it is
%     being written fails (MATLAB:load:notBinaryFile, seen on A8 in
%     orbitintegration's chunked run, its D-107). Such tests run serially,
%     after the pool. This function names them.
%
%     A test function writes shared state when its body calls one of
%     setpref, rmpref, addpref, savepath, shxTempDataPool (which set and
%     restored the pool preference until 13.0.0, and stays listed) or setup_shAnalysis (which can save the
%     path), or calls a local function of the same file that does, at any
%     depth. Comments are removed first; a call inside a character or
%     string literal counts, which errs towards running a test serially.
%     A classdef file is judged whole: any writer makes every test serial.
%
%   INPUTS
%     file        (1,1) string  path of a function-based or classdef test
%                               file
%     procedures  (1,N) string  ProcedureName of each test element to judge
%
%   OUTPUTS
%     tf          (1,N) logical  true where the test writes shared state
%
%   ACCURACY
%     Not applicable: no numerical result. The rule reads names, not
%     values: a writer reached through a function of ANOTHER file (other
%     than the two named above) is not seen.
%
%   ERRORS
%     none of its own; fileread's identifiers propagate.
%
%   See also runTest_shAnalysis, shxTestTier
%
%   Developed by Matthias Weigelt with the help of Claude (Claude Opus 5.5),
%   10-Dec-2026 (12.3.2).
arguments
    file (1,1) string
    procedures (1,:) string
end
code = regexprep(fileread(file), '%[^\n]*', '');
writer = '\<(setpref|rmpref|addpref|savepath|shxTempDataPool|setup_shAnalysis)\s*\(';
if ~isempty(regexp(code, '^\s*classdef\>', 'once'))
    tf = repmat(~isempty(regexp(code, writer, 'once')), 1, numel(procedures));
    return
end
parts = regexp(code, '(?m)^function\s+', 'split');
parts = parts(2:end);
names = strings(1, numel(parts));
for k = 1:numel(parts)
    head = regexp(parts{k}, '^[^\n]*', 'match', 'once');
    tok = regexp(head, ['^(?:\[[^\]]*\]\s*=\s*|\w+\s*=\s*)?(\w+)'], 'tokens', 'once');
    names(k) = tok{1};
end
bad = false(1, numel(parts));
for k = 1:numel(parts)
    bad(k) = ~isempty(regexp(parts{k}, writer, 'once'));
end
changed = true;
while changed
    changed = false;
    for k = find(~bad)
        for j = find(bad)
            if ~isempty(regexp(parts{k}, ['\<' char(names(j)) '\>'], 'once'))
                bad(k) = true;
                changed = true;
                break
            end
        end
    end
end
tf = ismember(procedures, names(bad));
end
