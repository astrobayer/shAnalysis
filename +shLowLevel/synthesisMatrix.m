function [Y, w, grid] = synthesisMatrix(idx, varargin)
%SYNTHESISMATRIX Dense SH synthesis matrix on a Gauss-Legendre grid.
%
%   [Y, W, GRID] = shLowLevel.synthesisMatrix(IDX) returns Y (Ngrid x P) with
%   f = Y*x for coefficient vectors x in IDX ordering (shLowLevel.shIndex), and
%   quadrature weights W (Ngrid x 1), normalized such that the discrete
%   analysis A = Y' * diag(W) is EXACT for band-limited fields:
%   A*Y = eye(P) to machine precision (asserted in the test suite).
%
%   Built on the single toolbox Legendre engine shLowLevel.legendreALF
%   (vectorized over all Gauss-Legendre latitudes in one call): the GL
%   nodes t in cos(colatitude) map to geocentric latitude lat = asin(t).
%
%   Grid: NLat Gauss-Legendre latitude rings, NLon equiangular
%   longitudes, latitude-major rows: row = (i-1)*NLon + j.
%
%   Inputs
%     idx  (1,1) struct  from shLowLevel.shIndex; its field Lmax is the
%          maximum degree (called Nmax elsewhere in the toolbox) and its
%          field minDegree is the Nmin option of shLowLevel.shIndex
%
%   Options
%     NLat (idx.Lmax + 1) (1,1) double  number of latitude rings
%     NLon (2*idx.Lmax + 2) (1,1) double  number of longitudes
%     GridOnly (false) (1,1) logical  return Y = [] and only the weights
%          and the grid. The matrix is NLat*NLon x P doubles - 0.9 GB at
%          Lmax 60 and OverSample 2, 5.6 GB at Lmax 96 - and a caller that
%          wants the grid (evalMask) must not pay for it
%
%   Outputs
%     Y      (NLat*NLon x idx.P) double   synthesis matrix ([] with GridOnly)
%     w      (NLat*NLon x 1)     double   quadrature weights, sum(w) = 1
%     grid  (1,1) struct  fields
%           theta   (NLat x 1) double  co-latitude of each ring [rad]
%           lambda  (NLon x 1) double  longitude of each column [rad]
%           latDeg  (NLat x 1) double  the same latitudes [deg]
%           lonDeg  (NLon x 1) double  the same longitudes [deg]
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    idx (1,1) struct
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("synthesisMatrix", string.empty, varargin);
if isempty(opts.NLat), opts.NLat = idx.Lmax + 1; end      % derived from the data argument
if isempty(opts.NLon), opts.NLon = 2*idx.Lmax + 2; end
[tGL, wGL] = shLowLevel.gaussLegendre(opts.NLat);
lat    = asin(tGL);                               % geocentric latitude [rad]
lambda = (0:opts.NLon-1)' * (2*pi/opts.NLon);
grid.theta  = pi/2 - lat;  grid.lambda = lambda;
grid.latDeg = rad2deg(lat);
grid.lonDeg = rad2deg(lambda);
w = kron(wGL(:) / (2*opts.NLon), ones(opts.NLon, 1));   % sum(w) = 1
if opts.GridOnly
    Y = [];
    return
end

% all Legendre functions for all rings in ONE call to the unified engine
Pall = shLowLevel.legendreALF(idx.Lmax, lat);            % (L+1)x(L+1)xNLat
lin  = sub2ind([idx.Lmax+1, idx.Lmax+1], idx.n+1, idx.m+1);

% longitude trig block (identical for every ring)
Trig = zeros(opts.NLon, idx.P);
iC = idx.cs == 0;
Trig(:, iC)  = cos(lambda * idx.m(iC)');
Trig(:, ~iC) = sin(lambda * idx.m(~iC)');

Y = zeros(opts.NLat * opts.NLon, idx.P);
for i = 1:opts.NLat
    Pb = Pall(:, :, i);
    Y((i-1)*opts.NLon + (1:opts.NLon), :) = Trig .* Pb(lin)';
end

end
