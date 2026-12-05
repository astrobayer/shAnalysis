function [obs, sigma2] = gridRecords(epGrid, obsEpochs, tol, getObs, sigma2)
%GRIDRECORDS One Kalman observation record per epoch of the output grid.
%
%   Package-private: called by shLowLevel.kalmanChain and
%   shLowLevel.regionalKalman.
%
%   OBS = gridRecords(EPGRID, OBSEPOCHS, TOL, GETOBS) is a (1 x T) struct
%   array with fields l, R, N and b, T = numel(EPGRID): record t is
%   GETOBS(k) for the observation epoch k nearest EPGRID(t) when it lies
%   within TOL, and all-empty (a gap) otherwise. GETOBS is called in grid
%   order, once per matched grid epoch.
%
%   [OBS, SIGMA2] = gridRecords(..., SIGMA2) calls GETOBS with three
%   outputs [record, s2, ctr], kalmanChain's record contract, and writes
%   every non-empty s2 into SIGMA2(ctr, k) - the per-epoch VCE variance
%   factors of its multi-center neq mode.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
T = numel(epGrid);
obs = repmat(struct('l', [], 'R', [], 'N', [], 'b', []), 1, T);
for t = 1:T
    [d, k] = min(abs(obsEpochs - epGrid(t)));
    if d <= tol
        if nargin < 5
            obs(t) = getObs(k);
        else
            [obs(t), s2k, ck] = getObs(k);
            if ~isempty(s2k)
                sigma2(ck, k) = s2k;
            end
        end
    end
end
end
