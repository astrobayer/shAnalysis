function [gt, rep] = greenlandChain(folder, gravisFolder, opts)
%GREENLANDCHAIN The validated GravIS Greenland ice-trend chain, one call.
%
%   [GT, REP] = shLowLevel.greenlandChain(FOLDER, GRAVISFOLDER, kn=KN)
%   reproduces guide chapters V1-V6 end to end: gravisL2B corrections
%   with the ICE-6G_D GIA rate, EWH synthesis on a global grid, a
%   pixel-wise trend + annual + semiannual fit, and the regularised
%   leakage inversion stopped on the discrepancy principle with the
%   TREND-matched noise level sigma_monthly/sqrt(Sxx) (the V4c lesson).
%   With the tested defaults and the COST-G RL02.1 series this returns
%   -226.2 Gt/yr against the published -231.1 (2.1%; span
%   2002-04..2023-02). That value is derived, not re-run: -225.7 was
%   measured with a 6371 km area radius, and the mass integral now uses
%   the EWH radius R, which scales every Gt figure by (R/6371 km)^2 =
%   1.00224 exactly (the inversion does not depend on it). Every input
%   is exchangeable for sensitivity studies; every step lands in REP.
%
%   Inputs
%     folder        (1,1) string  monthly GSM-2_*.gfc folder
%     gravisFolder  (1,1) string  GravIS aux folder; "" (default) uses
%                   the frozen data/gravis copies shipped with the
%                   toolbox (see gravisL2B), which also hold BasinFile;
%                   GravisFolder= is the same input by name
%
%   Options
%     kn            ([])  load Love numbers (degree,kn) or column
%                   vector - REQUIRED, the empty default errors: no
%                   frame is assumed for you
%     BasinFile     ("basins_GIS.json")  GravIS GeoJSON of the target
%                   basins ([lon lat] rings, read by shLowLevel.readBasin - see
%                   https://gravis.gfz.de/basins/GIS)
%     NeighbourBoxes ([60 84 232 300; 63 67 335 347; 76 81 10 34])
%                   the guide-V2 Canadian Arctic, Iceland and Svalbard
%                   boxes, [latMin latMax lonMin lonMax] rows, lon in
%                   [0, 360)
%                   every region that can hold mass belongs in the
%                   leakage mask; [] disables the union
%     GIAFile       ("GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz")
%     Filter        ("gauss445")  filter DECLARED to the inversion and
%                   applied to the synthesis ("none" | "gaussN")
%     SpanEnd       (2023.099)    published-trend span (guide V3)
%     GridStep      (1)           synthesis grid step [deg]
%     NoiseLevel    (NaN)         NaN: derive sigma_trend from the
%                   open-ocean residual RMS and the regressor power
%                   (V4c); a number overrides it
%     OceanMask     ([])          USER-SUPPLIED open-ocean mask for the
%                   sigma_trend policy (logical grid or @(lat,lon)
%                   handle; see oceanRMS - no coastline is assumed).
%                   REQUIRED unless NoiseLevel is numeric. The mask
%                   must be FALSE over land: a pure latitude band lets
%                   continental hydrology inflate sigma and the
%                   inversion stops early (verified: -221.2 instead of
%                   -226.1 Gt/yr, scaled as above). Guide V4c ships a crude
%                   continent-box mask that reproduces the headline
%                   number.
%     MaxIter       (400)
%     TrendGrid     ([])          precomputed struct from a previous
%                   REP (fields trendGrid, lat, lon, sigTrend) - skips
%                   the synthesis/fit stage for sensitivity studies
%     GM            (3.986004415e14), R (6378136.3)
%     Quiet         (false)
%     GravisFolder  ("")  the GravIS aux folder as a name-value argument,
%                   as obpChain and oceanChain take it (v10.6.0); the
%                   same input as GRAVISFOLDER
%
%   Outputs
%     gt   (1,1) double  ice-mass trend over the basin mask [Gt/yr]
%     rep  (1,1) struct  as returned by shLowLevel.gravisRegionChain,
%          which this function delegates to and which documents every
%          field: trendGrid, lat, lon, sigTrend, residRMS, mask,
%          unionMask, m, iterations, stoppedBy, steps, l2b, version,
%          created
%
%   Error identifiers
%     shLowLevel:greenlandChain:twoGravisFolders
%         GRAVISFOLDER and GravisFolder= are both given and differ
%     (the engine's identifiers: see shLowLevel.gravisRegionChain)
%
%   Example
%     kn = readmatrix("loadLoveNumbers_Gegout97.txt", FileType="text", ...
%         NumHeaderLines=2);
%     oc = @(la,lo) abs(la) <= 66 & ~yourLandFcn(la,lo);   % FALSE over land
%     [gt, rep] = shLowLevel.greenlandChain("E:/series/COSTG", ...
%         "E:/GravIS", kn = kn, OceanMask = oc);
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.8).
arguments
    folder (1,1) string
    gravisFolder (1,1) string = ""
    opts.kn double = []
    opts.BasinFile (1,1) string = "basins_GIS.json"
    opts.NeighbourBoxes double = [60 84 232 300; 63 67 335 347; 76 81 10 34]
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
        error('shLowLevel:greenlandChain:twoGravisFolders', ...
            ['GRAVISFOLDER (%s) and GravisFolder= (%s) differ; give the ' ...
             'GravIS folder once.'], gravisFolder, opts.GravisFolder);
    end
    gravisFolder = opts.GravisFolder;
end
opts = rmfield(opts, 'GravisFolder');
[gt, rep] = shLowLevel.gravisRegionChain("greenland", folder, gravisFolder, opts);
end
