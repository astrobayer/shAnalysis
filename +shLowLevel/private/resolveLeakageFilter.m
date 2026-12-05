function [w, name, msg] = resolveLeakageFilter(F, nmax)
%RESOLVELEAKAGEFILTER Build the filter a spec names, for the leakage lanes.
%
%   Package-private: called by shLowLevel.leakageCorrect,
%   shLowLevel.leakageDataDriven and shLowLevel.gridScaling.
%
%   [W, NAME, MSG] = resolveLeakageFilter(F, NMAX) reads the filter spec F
%   with shLowLevel.filterSpec, so the vocabulary has one parser (A25),
%   and returns the weights W ([] for "none", the Gaussian degree weights
%   to NMAX, the W struct as given, or the DDK matrix read to NMAX) and
%   the spec's NAME. It never raises for a bad spec: MSG is "" on success
%   and filterSpec's reason otherwise (W and NAME then empty), so each
%   caller raises its own badFilter identifier, as it did when each held
%   a copy of this function (moved out unchanged in v10.4.4).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
w = []; name = "";
[spec, msg] = shLowLevel.filterSpec(F);
if msg ~= ""
    return
end
name = spec.name;
switch spec.kind
    case "W"
        w = spec.W;
    case "none"
        w = [];
    case "gauss"
        w = shLowLevel.shGaussianWeights(nmax, spec.radiusKm);
    otherwise
        w = shLowLevel.readDDK(char(spec.name), Nmax = nmax);
end
end
