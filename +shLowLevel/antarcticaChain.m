function [gt, rep] = antarcticaChain(folder, gravisFolder, opts)
%ANTARCTICACHAIN The validated GravIS Antarctica ice-trend chain.
%
%   [GT, REP] = shLowLevel.antarcticaChain(FOLDER, GRAVISFOLDER, kn=KN)
%   runs the same chain as greenlandChain with the 25 GravIS AIS
%   drainage-basin polygons as the mask (guide chapter V7). With the
%   tested defaults and COST-G RL02.1 this returns -126.0 Gt/yr against
%   the AWI joint-inversion -146.9 (derived, not re-run: -125.7 measured
%   with a 6371 km area radius, times (R/6371 km)^2 = 1.00224 for the
%   EWH radius R the mass integral uses) - read V7 before interpreting the
%   14%: it is the documented distance between map-based estimators and
%   the Sasgen forward-modelling class (the official TU Dresden kernel
%   grid shows the same per-basin damping, correlation 0.905), and the
%   GIA correction (+52.3 Gt/yr over the AIS, scaled alike) is not
%   optional here.
%   REP.basins reports the per-basin masses over the 25 polygons.
%
%   Inputs
%     folder        (1,1) string  monthly GSM-2_*.gfc folder
%     gravisFolder  (1,1) string  GravIS aux folder; "" (default) uses
%                   the shipped data/gravis copies (see gravisL2B);
%                   GravisFolder= is the same input by name
%
%   Options
%     kn            ([])  load Love numbers (degree,kn) - REQUIRED,
%                   the empty default errors: no frame is assumed
%     BasinFile     ("basins_AIS.json")  GravIS AIS GeoJSON
%                   (https://gravis.gfz.de/basins/AIS; [lon lat] rings,
%                   read by shLowLevel.readBasin, which closes the polar
%                   ring of basin 302 through the pole since v5.21.0)
%     NeighbourBoxes ([])         Antarctica has no land neighbours
%     GIAFile       ("GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz")
%     Filter        ("gauss445")  as in greenlandChain
%     SpanEnd       (2023.099)  keep epochs <= SpanEnd [decimal yr]
%     GridStep      (1)  synthesis graticule step [deg]
%     NoiseLevel    (NaN)  sigma_trend policy, see greenlandChain
%     OceanMask     ([])   REQUIRED unless NoiseLevel is numeric; must
%                   be false over land (see greenlandChain)
%     MaxIter       (400), TrendGrid ([])
%     GM            (3.986004415e14), R (6378136.3)
%     Quiet         (false)
%     GravisFolder  ("")  the GravIS aux folder as a name-value argument,
%                   as obpChain and oceanChain take it (v10.6.0); the
%                   same input as GRAVISFOLDER
%
%   Outputs
%     gt   (1,1) double  total AIS trend over the basin union [Gt/yr]
%     rep  (1,1) struct  as returned by shLowLevel.gravisRegionChain -
%          the same fields as greenlandChain, with basins filled: a table
%          of name and gt integrated per GravIS polygon
%
%   Error identifiers
%     shLowLevel:antarcticaChain:twoGravisFolders
%         GRAVISFOLDER and GravisFolder= are both given and differ
%     (the engine's identifiers: see shLowLevel.gravisRegionChain)
%
%   Example
%     kn = readmatrix("loadLoveNumbers_Gegout97.txt", FileType="text", ...
%         NumHeaderLines=2);
%     oc = @(la,lo) abs(la) <= 66 & ~yourLandFcn(la,lo);   % FALSE over land
%     [gt, rep] = shLowLevel.antarcticaChain("E:/series/COSTG", ...
%         "E:/GravIS", kn = kn, OceanMask = oc);
%     rep.basins
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.8).
arguments
    folder (1,1) string
    gravisFolder (1,1) string = ""
    opts.kn double = []
    opts.BasinFile (1,1) string = "basins_AIS.json"
    opts.NeighbourBoxes double = []
    opts.GIAFile (1,1) string = "GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz"
    opts.Filter (1,1) string = "gauss445"
    opts.SpanEnd (1,1) double = 2023.099
    opts.GridStep (1,1) double {mustBePositive} = 1
    opts.NoiseLevel (1,1) double = NaN
    opts.OceanMask = []
    opts.MaxIter (1,1) double {mustBeInteger, mustBePositive} = 400
    opts.TrendGrid = []
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.Quiet (1,1) logical = false
    opts.GravisFolder (1,1) string = ""
end
% GravisFolder= is the positional GRAVISFOLDER by name (D-001, v10.6.0);
% the engine takes the folder positionally, so the option leaves OPTS
if strlength(opts.GravisFolder) > 0
    if strlength(gravisFolder) > 0 && gravisFolder ~= opts.GravisFolder
        error('shLowLevel:antarcticaChain:twoGravisFolders', ...
            ['GRAVISFOLDER (%s) and GravisFolder= (%s) differ; give the ' ...
             'GravIS folder once.'], gravisFolder, opts.GravisFolder);
    end
    gravisFolder = opts.GravisFolder;
end
opts = rmfield(opts, 'GravisFolder');
[gt, rep] = shLowLevel.gravisRegionChain("antarctica", folder, gravisFolder, opts);
end
