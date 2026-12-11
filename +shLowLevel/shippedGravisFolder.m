function p = shippedGravisFolder()
%SHIPPEDGRAVISFOLDER Frozen GravIS copies shipped with the toolbox (not the pool's GravIS folder).
%
%   P = shLowLevel.shippedGravisFolder() returns the absolute path of the
%   data/gravis folder shipped with the toolbox: frozen (2026-08-12)
%   copies of the GravIS COST-G Level-2B auxiliary files and the GravIS
%   basin polygons that gravisL2B, greenlandChain, antarcticaChain,
%   twsChain, obpChain and oceanChain use when no GravIS folder is given.
%   The correction tables trail the monthly solutions - for epochs after
%   the freeze fetch fresh copies (see data/gravis/README.md, or
%   shLowLevel.downloadData("gravis", DataPool = POOL)) and pass that folder as
%   GRAVISFOLDER or GravisFolder=.
%
%   This is not the data pool's GravIS folder: that one,
%   shLowLevel.dataLocation("GravisFolder") (<dataFolder>/GravIS), holds
%   what shLowLevel.downloadData fetched, and no chain reads it on its
%   own. Named shLowLevel.gravisDataFolder before 10.6.0.
%   Removed in 11.0.0: shLowLevel.gravisDataFolder (use this function).
%
%   Inputs
%     (none)
%   Outputs
%     p  (1,1) string  absolute folder path
%
%   Example
%     dir(shLowLevel.shippedGravisFolder())
%
%   Error identifiers
%     shLowLevel:shippedGravisFolder:missing
%         the shipped data/gravis folder is absent - a broken installation
%
%   See also shLowLevel.gravisL2B, shLowLevel.dataLocation
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.8); renamed from gravisDataFolder with the help of
%   Claude (Opus 5.5), 2026-12-05 (v10.6.0).
here = fileparts(mfilename('fullpath'));           % .../+shLowLevel
p = string(fullfile(fileparts(here), 'data', 'gravis'));
if ~isfolder(p)
    error('shLowLevel:shippedGravisFolder:missing', ...
        'Shipped data folder not found: %s (broken installation?).', p);
end
end
