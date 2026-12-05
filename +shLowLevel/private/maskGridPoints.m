function [im, lat, lon] = maskGridPoints(mask, qgrid)
%MASKGRIDPOINTS The grid points where a region mask is positive.
%
%   Package-private: called by shLowLevel.regionalBasis,
%   shLowLevel.regionalProcessModel and shLowLevel.regionalKalman.
%
%   [IM, LAT, LON] = maskGridPoints(MASK, QGRID) returns the linear
%   indices IM of the entries of MASK above zero, and the latitudes LAT
%   and longitudes LON [deg] of those points. MASK is laid out on the
%   quadrature grid QGRID (fields latDeg, lonDeg) of
%   shLowLevel.synthesisMatrix, longitude running fastest.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
nLon = numel(qgrid.lonDeg);
im = find(mask > 0);
lat = qgrid.latDeg(ceil(im / nLon));
lon = qgrid.lonDeg(mod(im - 1, nLon) + 1);
end
