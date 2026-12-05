function bf = resolveBasinFile(basinFile, gravisFolder)
%RESOLVEBASINFILE Find a GravIS basin GeoJSON: path, GRAVISFOLDER, data/gravis.
%
%   Package-private: called by shLowLevel.gravisRegionChain and
%   shLowLevel.twsChain.
%
%   BF = resolveBasinFile(BASINFILE, GRAVISFOLDER) returns the first
%   existing file of: BASINFILE as a path, BASINFILE inside GRAVISFOLDER,
%   BASINFILE inside the shipped data/gravis copy
%   (shLowLevel.shippedGravisFolder) - the polygons do not trail the
%   solutions as the tables do (v5.31.3). It never raises: BF is "" when
%   none exists, and each caller raises its own missingBasins identifier
%   naming where to fetch the file. Moved out of the two chains unchanged
%   (v10.4.4).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
bf = "";
for c = [string(basinFile), ...
        string(fullfile(char(gravisFolder), char(basinFile))), ...
        string(fullfile(char(shLowLevel.shippedGravisFolder()), char(basinFile)))]
    if isfile(c), bf = c; break; end
end
end
