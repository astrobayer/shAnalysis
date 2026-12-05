function E = synthesizeEwhStack(Cs, Ss, GM, R, lat, lon, kn)
%SYNTHESIZEEWHSTACK EWH grids of a coefficient stack, epoch by epoch.
%
%   Package-private: called by shLowLevel.gravisRegionChain,
%   shLowLevel.obpChain and shLowLevel.oceanChain.
%
%   E = synthesizeEwhStack(CS, SS, GM, R, LAT, LON, KN) synthesizes each
%   page k of the (nmax+1)x(nmax+1)xT stacks CS, SS with
%   shLowLevel.shSynthesis (Quantity "ewh", load Love numbers KN, Nmin 0)
%   on the grid LAT x LON and returns E, numel(LAT) x numel(LON) x T, in
%   metres. The Legendre table of the first epoch is passed back as 'P'
%   to every later one, so it is built once. Moved out of the three chains
%   unchanged (v10.4.4); a loop that does more per epoch (twsChain's basin
%   means, oceanChain's GAA match) keeps its own.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
T = size(Cs, 3);
E = zeros(numel(lat), numel(lon), T); Pl = [];
for k = 1:T
    if isempty(Pl)
        [E(:,:,k), ~, ~, Pl] = shLowLevel.shSynthesis(Cs(:,:,k), ...
            Ss(:,:,k), GM, R, lat, lon, 'Quantity','ewh', 'kn',kn, 'Nmin',0);
    else
        E(:,:,k) = shLowLevel.shSynthesis(Cs(:,:,k), Ss(:,:,k), ...
            GM, R, lat, lon, 'Quantity','ewh', 'kn',kn, 'Nmin',0, 'P',Pl);
    end
end
end
