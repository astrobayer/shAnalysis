function out = ternary(cond, a, b)
%TERNARY A if COND is true, else B, each returned as given.
%
%   Package-private: called by shLowLevel.designFilter, kalmanChain,
%   makeTutorials, neqClimatology, readDDK, regionalKalman, writeGFC and
%   writeGrid, and by the private fetchDDK, fetchICGEM, fetchLoveNumbers,
%   fetchMascon, fetchTN and fetchVerifySwap.
%
%   OUT = ternary(COND, A, B) is A when COND is true and B otherwise; the
%   class of OUT is that of the value chosen (no conversion).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
if cond, out = a; else, out = b; end
end
