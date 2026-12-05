function A = harmonicDesign(ep, T)
%HARMONICDESIGN Design matrix of offset, trend, annual and semi-annual terms.
%
%   Package-private: called by shLowLevel.gravisRegionChain,
%   shLowLevel.twsChain and shLowLevel.oceanChain.
%
%   A = harmonicDesign(EP, T) returns the T x 6 matrix
%   [1, EP - mean(EP), cos(2 pi EP), sin(2 pi EP), cos(4 pi EP),
%   sin(4 pi EP)] for the T epochs EP (column, decimal years): the trend
%   is column 2, the annual cosine and sine columns 3 and 4. Moved out of
%   the three chains unchanged (v10.4.4).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
A = [ones(T,1), ep-mean(ep), cos(2*pi*ep), sin(2*pi*ep), ...
     cos(4*pi*ep), sin(4*pi*ep)];
end
