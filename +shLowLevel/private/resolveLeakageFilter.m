function [w, name, msg] = resolveLeakageFilter(F, nmax)
%RESOLVELEAKAGEFILTER Build the filter a spec names, for the leakage lanes.
%
%   Package-private: called by shLowLevel.leakageCorrect,
%   shLowLevel.leakageDataDriven and shLowLevel.gridScaling.
%
%   [W, NAME, MSG] = resolveLeakageFilter(F, NMAX) reads the filter spec F
%   with shLowLevel.filterSpec, so the vocabulary has one parser (A25),
%   and returns the weights W ([] for "none", the Gaussian degree weights
%   to NMAX, or the W struct as given) and the spec's NAME. A DDK NAME
%   ("DDK3") is not admitted since v13.0.0: reading it needs the folder
%   of the released files, which nothing looks up any more, so a DDK is
%   passed as its W struct (shLowLevel.readDDK("DDK3", DDKFolder = F));
%   MSG says so. It never raises for a bad spec: MSG is "" on success
%   and filterSpec's reason otherwise (W and NAME then empty), so each
%   caller raises its own badFilter identifier, as it did when each held
%   a copy of this function (moved out unchanged in v10.4.4).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4); DDK names not admitted, by Claude (Fable 5.2),
%   2026-12-11 14:40 UTC (v13.0.0).
w = []; name = "";
[spec, msg] = shLowLevel.filterSpec(F, Allowed = ["none", "gauss", "W"]);
if msg ~= ""
    if (ischar(F) || isstring(F)) && isscalar(string(F)) && ...
            ~isempty(regexp(char(F), '^[Dd][Dd][Kk][1-8]$', 'once'))
        msg = msg + " A DDK is passed as its W struct: Filter = " + ...
            "shLowLevel.readDDK(""" + upper(string(F)) + """, DDKFolder = " + ...
            "FOLDER); no DDK folder is looked up (v13.0.0).";
    end
    return
end
name = spec.name;
switch spec.kind
    case "W"
        w = spec.W;
    case "none"
        w = [];
    otherwise                            % "gauss"
        w = shLowLevel.shGaussianWeights(nmax, spec.radiusKm);
end
end
