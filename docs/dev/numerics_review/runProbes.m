function r = runProbes(repoRoot)
%RUNPROBES Run the numerics-review probes (shAnalysis 9.3.1 review, 2026-12-04).
%   r = runProbes('C:\path\to\shAnalysis') puts the repo and its tests on the
%   path and runs all six probe classes. Defect probes FAIL on 8909131b and
%   pass once the defect is fixed; claim probes pass now.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    repoRoot (1,1) string
end
old = path; restore = onCleanup(@() path(old));
addpath(repoRoot, fullfile(repoRoot, 'tests'), fileparts(mfilename('fullpath')));
here = fileparts(mfilename('fullpath'));
r = runtests(arrayfun(@(g) fullfile(here, sprintf('probes_g%d.m', g)), 1:6, 'UniformOutput', false));
disp(table(r));
end
