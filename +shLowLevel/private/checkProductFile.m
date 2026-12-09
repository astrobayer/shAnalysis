function checkProductFile(f, name)
%CHECKPRODUCTFILE Refuse a download that is not the product it is named as.
%
%   Package-private: called only through shLowLevel.downloadData's lanes
%   (fetchGravIS, fetchMascon, and fetchITSG for the SINEX normal
%   equations since v12.1.0), which keep a fresh copy only when this
%   returns. Refused, with shLowLevel:downloadData:badFile: an empty file;
%   an HTML page under a data name (a server's error page with status
%   200); a .nc without netCDF magic or whose header ncinfo cannot read; a
%   .gz without gzip magic; a .json that is not GeoJSON (no features).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-01 (v9.2.0).
d = dir(f);
if isempty(d) || d.bytes == 0
    error('shLowLevel:downloadData:badFile', '%s arrived empty.', name);
end
% raw bytes: a char read would pass them through the file encoding
fid = fopen(f, 'r'); head = double(fread(fid, 512, '*uint8')'); fclose(fid);
starts = @(m) numel(head) >= numel(m) && isequal(head(1:numel(m)), m);
if endsWith(name, [".nc", ".gz"])
    % binary products: netCDF magic ("CDF" classic, 0x89 "HDF" netCDF-4),
    % gzip 1f 8b - all three read from the GravIS files on 2026-12-01
    ok = (endsWith(name, ".nc") && (starts(double('CDF')) || ...
        starts([137 72 68 70]))) || (endsWith(name, ".gz") && starts([31 139]));
    if endsWith(name, ".nc") && ok
        try
            ncinfo(char(f));                  % the header must parse
        catch
            ok = false;
        end
    end
else
    ok = ~startsWith(strtrim(char(head)), '<');   % not an HTML page
    if ok && endsWith(name, ".json")
        try
            g = jsondecode(fileread(f));
            ok = isstruct(g) && isfield(g, 'features');
        catch
            ok = false;
        end
    end
end
if ~ok
    error('shLowLevel:downloadData:badFile', ...
        '%s is not a valid %s file (an error page or a truncated transfer).', ...
        name, extOf(name));
end
end

function e = extOf(name)
[~, ~, e] = fileparts(char(name));
end
