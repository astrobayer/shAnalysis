function p = gravisDataFolder()
%GRAVISDATAFOLDER DEPRECATED since 10.6.0: use shLowLevel.shippedGravisFolder.
%
%   P = shLowLevel.gravisDataFolder() warns and returns
%   shLowLevel.shippedGravisFolder(): the path of the frozen GravIS
%   copies shipped with the toolbox (data/gravis). The new name tells it
%   apart from the data pool's GravIS folder,
%   shLowLevel.dataLocation("GravisFolder"). Removed in 11.0.0.
%
%   Inputs
%     (none)
%   Outputs
%     p  (1,1) string  absolute folder path, as shippedGravisFolder
%
%   Example
%     dir(shLowLevel.shippedGravisFolder())    % not gravisDataFolder
%
%   Error identifiers
%     shLowLevel:gravisDataFolder:deprecatedName
%         warning - the old name was called; call shippedGravisFolder
%
%   See also shLowLevel.shippedGravisFolder
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.8); deprecated with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.6.0).
warning('shLowLevel:gravisDataFolder:deprecatedName', ...
    ['gravisDataFolder is deprecated since 10.6.0 and will be removed in ' ...
     '11.0.0; call shLowLevel.shippedGravisFolder instead.']);
p = shLowLevel.shippedGravisFolder();
end
