function [G, lam, info] = slepianBasis(idx, region, opts)
%SLEPIANBASIS Spatially concentrated (Slepian) basis for a region.
%
%   [G, LAM, INFO] = shLowLevel.slepianBasis(IDX, REGION) solves the spherical
%   concentration problem of Simons et al. (2006): find band-limited
%   functions g = Y*x maximizing the energy fraction inside REGION,
%       lambda = (x' K x) / (x' x),   K = Y' diag(w .* mask) Y,
%   by symmetric eigendecomposition of the localization kernel K
%   (Gauss-Legendre quadrature of the region as quantised to the
%   quadrature grid, see Accuracy). Columns of G are the Slepian
%   taper coefficient vectors, orthonormal (G'G = I), sorted by
%   concentration LAM (in [0,1], descending). The Shannon number
%   N = sum(LAM) = areaFraction * P tells how many tapers are usefully
%   concentrated - regional analysis then estimates only ~N coefficients
%   instead of P, the well-posed alternative to Kaula-regularized
%   least squares on regional grids.
%
%   Typical use (regional estimate from global coefficients x):
%       a  = G(:,1:K)' * x;          % Slepian-domain coefficients
%       xR = G(:,1:K) * a;           % regional reconstruction
%
%   Inputs
%     idx     struct  shLowLevel.shIndex (P x P eig: fine to Lmax ~ 60-96)
%     region  handle | polygon | mask   (see shLowLevel.evalMask)
%   Options
%     NKeep (round(Shannon))  columns of G to return, at most P; [] =
%               max(1, round(Shannon number))
%     BufferKm (0), R (6378136.3)  passed to shLowLevel.evalMask
%     OverSample (2)  refinement factor of the quadrature grid the
%         mask is evaluated on; the Gauss rule uses
%         OverSample*(Lmax+1) latitude rings, so a higher value
%         resolves the region boundary more finely at quadratic cost.
%         Raise it for accurate concentrations (see Accuracy)
%   Outputs
%     G     (P,NKeep) double  taper coefficient vectors, G'G = I
%     lam   (NKeep,1) double  concentrations, descending in [0,1]
%     info  (1,1) struct  fields
%           shannon       (1,1) double  the Shannon number,
%                         areaFraction*P (exact by the addition theorem
%                         for the quantised region)
%           areaFraction  (1,1) double  the quantised region's area /
%                         4pi; its ratio to the true area is the error
%                         of the Shannon number
%           lamAll        (P x 1) double  every concentration eigenvalue,
%                         not only the retained ones
%
%   Validated (Python, 30-deg polar cap, Lmax=12): lam in [0,1] to 4e-16,
%   G'G-I ~ 3e-15, trace(K) = quadrature-area * P exactly.
%
%   Accuracy: the quadrature is exact for the region AS QUANTISED to the
%   grid (each node is in or out), not for the region itself, so the
%   boundary quantisation is the error. Against the exact concentration
%   kernel of a 30-deg polar cap at Lmax 12 (measured on R2026a): at the
%   default OverSample 2 the Shannon number is -7.5 % off and the top 12
%   concentrations lambda are off by up to 0.070; at OverSample 8,
%   -1.9 % and 0.018. The error is not monotone in OverSample (4: -10.9 %,
%   16: -2.8 % for this cap, whose edge runs along a ring), so use
%   OverSample 8 or more where lambda matters, and compare
%   info.areaFraction with the region's true area: the two differ by
%   exactly the relative error of the Shannon number.
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    idx (1,1) struct
    region
    opts.NKeep double = []
    opts.BufferKm (1,1) double = 0
    opts.R (1,1) double = 6378136.3
    opts.OverSample (1,1) double {mustBeInteger, mustBePositive} = 2
end
[mask, ~] = shLowLevel.evalMask(idx, region, BufferKm = opts.BufferKm, ...
    R = opts.R, OverSample = opts.OverSample);
[Y, w] = shLowLevel.synthesisMatrix(idx, ...
    NLat = opts.OverSample * (idx.Lmax + 1), ...
    NLon = opts.OverSample * (2 * idx.Lmax + 2));
K = Y' * ((w .* mask) .* Y);
K = (K + K') / 2;
[G, D] = eig(K);
lamAll = min(max(real(diag(D)), 0), 1);
[lamAll, ord] = sort(lamAll, 'descend');
G = G(:, ord);
areaFrac = w' * mask;
shannon = areaFrac * idx.P;
nk = opts.NKeep;
if isempty(nk), nk = max(1, round(shannon)); end
nk = min(nk, idx.P);
info = struct('shannon', shannon, 'areaFraction', areaFrac, 'lamAll', lamAll);
lam = lamAll(1:nk);
G = G(:, 1:nk);
end
