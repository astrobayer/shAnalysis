function s = climatologySeries(clim, ts)
%CLIMATOLOGYSERIES The climatology CLIM evaluated at the epochs of TS.
%
%   Package-private: called by shLowLevel.kalmanChain and
%   shLowLevel.regionalKalman.
%
%   S = climatologySeries(CLIM, TS) evaluates the shClimatology CLIM at
%   every epoch of the shSeries TS and returns the result as an shSeries
%   with TS's degree, epochs, GM and R, so that TS - S is epoch-matched.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
n1 = ts.nmax + 1;
nT = ts.nEpochs;
C = zeros(n1, n1, nT);
S = C;
for k = 1:nT
    g = clim.evalAt(ts.epochs(k));
    C(:, :, k) = g.C;
    S(:, :, k) = g.S;
end
s = shSeries(C, Ss = S, Epochs = ts.epochs, GM = ts.GM, R = ts.R);
end
