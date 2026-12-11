function mas = readMascon(filename)
%READMASCON Read a GRACE/GRACE-FO mascon netCDF (JPL / CSR / GSFC style).
%
%   MAS = shLowLevel.readMascon(FILENAME) reads gridded mascon solutions for
%   comparison against the SH chain (base MATLAB: ncread/ncinfo, no
%   toolboxes). Variable names are auto-detected among the layouts used
%   by JPL RL06 ('lwe_thickness'), CSR RL06 ('lwe_thickness'), and
%   generic 'lwe'/'water_thickness'; CF time units "<days | hours |
%   minutes | seconds> since Y-M-D[ h:m[:s]]" (one- or two-digit month,
%   day and clock fields) are converted to decimal years.
%
%   VERIFIED LAYOUTS. The dimension order differs between products, and
%   the reader permutes to (lat, lon, time) whatever it finds:
%     JPL RL06.3Mv04 CRI   lwe_thickness(time, lat, lon), 0.5 deg,
%                          lat ascending -89.75..89.75, lon 0.25..359.75,
%                          time "days since 2002-01-01", units cm
%     CSR RL0603           lwe_thickness(lon, lat, time), 0.25 deg,
%                          time attribute named 'Units' (capital U) -
%                          attribute names are matched case-insensitively
%                          since netCDF producers differ here
%   That file also carries uncertainty, land_mask, scale_factor,
%   mascon_ID and GAD, which this reader ignores - read them with ncread
%   if you need them.
%
%   LATITUDES ARE AS STORED. Mascon grids are conventionally GEODETIC
%   while this toolbox synthesises on GEOCENTRIC latitudes, and the two
%   differ by up to 0.19 deg (about 21 km, or 0.4 of a 0.5-degree
%   mascon cell) around 45 deg latitude. Convert with
%   shLowLevel.geodetic2geocentric before comparing against a
%   synthesised field, or the comparison carries a systematic
%   mid-latitude shift that looks like a real discrepancy.
%
%   Inputs
%     filename  char/string  .nc path
%   Outputs
%     mas  (1 x 1) struct  fields
%          lat    (nlat,1) double [deg]  as stored - typically GEODETIC;
%                 convert with shLowLevel.geodetic2geocentric before
%                 synthesizing SH fields on this grid!
%          lon    (nlon,1) double [deg, 0..360)
%          ewh    (nlat,nlon,T) double  [cm or m AS STORED - check
%                 mas.units]
%          units  (1,1) string  the EWH variable's units attribute
%          epochs (T,1) double  decimal years
%          file   (1,1) string  path of the file read
%   Removed in 11.0.0: epoch, name (use epochs, file).
%
%   The step-by-step mascon-comparison workflow (epoch matching, EWH
%   synthesis on this grid, stats) is in the workflow guide PDF, sec.
%   "Comparing against mascons".
%
%   Errors loudly (shLowLevel:readMascon:*) rather than guessing: unknown
%   variable layouts, missing or unrecognized time units, and ambiguous
%   grid orientation all raise identified errors instead of returning a
%   plausible-looking wrong result.
%
%   Error identifiers
%     shLowLevel:readMascon:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:readMascon:ambiguousShape
%         a square grid cannot be oriented without named dimensions
%     shLowLevel:readMascon:badShape
%         the EWH variable has neither the lat x lon nor the lon x lat
%         shape of the coordinate vectors
%     shLowLevel:readMascon:fileNotFound
%         the file does not exist
%     shLowLevel:readMascon:noTimeUnits
%         the time variable carries no units attribute, so it cannot be
%         converted to decimal years
%     shLowLevel:readMascon:unknownLayout
%         no EWH, lat, lon and time variable could be recognised
%     shLowLevel:readMascon:unknownTimeUnits
%         the time units are not "<days | hours | minutes | seconds>
%         since <date>"
%
%   Claude (Fable 5), 2026-08-07; CSR support + loud time units: 2026-08-12 (v3.8.6).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
%   Absolute paths, or a bare name on the MATLAB path: Claude (Fable 5.2,
%   Opus 5.5), 2026-12-11 (v13.0.0).
arguments
    filename {mustBeTextScalar}
end
[filename, isOk] = resolveDataFile(filename);
if ~isOk
    error('shLowLevel:readMascon:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end
filename = char(filename);
assert(isfile(filename), 'shLowLevel:readMascon:fileNotFound', 'File not found: %s', filename);
info = ncinfo(filename);
vars = string({info.Variables.Name});
pick = @(cands) cands(find(ismember(cands, vars), 1));
vE = pick(["lwe_thickness", "lwe", "water_thickness", "ewh"]);
vLa = pick(["lat", "latitude"]);
vLo = pick(["lon", "longitude"]);
vT = pick(["time", "t"]);
assert(~isempty(vE) && ~isempty(vLa) && ~isempty(vLo) && ~isempty(vT), ...
    'shLowLevel:readMascon:unknownLayout', ...
    'Could not find EWH/lat/lon/time variables among: %s', strjoin(vars, ', '));
mas.lat = double(ncread(filename, vLa)); mas.lat = mas.lat(:);
mas.lon = double(ncread(filename, vLo)); mas.lon = mod(mas.lon(:), 360);
tRaw = double(ncread(filename, vT)); tRaw = tRaw(:);
% attribute names are NOT standardized in case: JPL writes 'units', CSR
% RL0603 writes 'Units'. ncreadatt is case-sensitive, so look the name up
% case-insensitively in the ncinfo metadata instead of guessing.
tu = localAtt(info, vT, 'units');
assert(~isempty(tu), 'shLowLevel:readMascon:noTimeUnits', ...
    ['Time variable ''%s'' carries no units attribute - cannot convert ' ...
     'to decimal years. Read the file with ncread and convert manually.'], vT);
% the toolbox's one CF time decoder, shared with readGrid since v5.8.0 -
% the pattern this reader had of its own took two-digit months only
[ep, why] = cfTimeToYears(tRaw, tu);
if why ~= ""
    error('shLowLevel:readMascon:unknownTimeUnits', ...
        ['%s. Refusing to guess: returning the raw values as decimal ' ...
         'years once shipped raw days silently.'], why);
end
mas.epochs = ep;
E = double(ncread(filename, vE));
% normalize to (lat, lon, time) by DIMENSION NAME, not by size: a size
% heuristic cannot disambiguate a square grid (nlat == nlon) and would
% silently transpose it. Names are authoritative in every real product.
iv = strcmp({info.Variables.Name}, vE);
dn = lower(string({info.Variables(iv).Dimensions.Name}));
pLat = find(dn == lower(string(vLa)) | dn == "lat" | dn == "latitude", 1);
pLon = find(dn == lower(string(vLo)) | dn == "lon" | dn == "longitude", 1);
pT   = find(dn == lower(string(vT))  | dn == "time" | dn == "t", 1);
if numel([pLat pLon pT]) == 3
    E = permute(E, [pLat pLon pT]);
else
    % fall back to the size heuristic only where it is unambiguous
    sz = size(E); nlat = numel(mas.lat); nlon = numel(mas.lon);
    assert(nlat ~= nlon, 'shLowLevel:readMascon:ambiguousShape', ...
        ['Cannot orient a square %dx%d grid without named dimensions ' ...
         '(EWH dims: %s).'], nlat, nlon, strjoin(cellstr(dn), ','));
    if isequal(sz(1:2), [nlon nlat])
        E = permute(E, [2 1 3]);
    elseif ~isequal(sz(1:2), [nlat nlon])
        error('shLowLevel:readMascon:badShape', 'EWH variable shaped %s.', mat2str(sz));
    end
end
mas.ewh = E;
mas.units = string(localAtt(info, vE, 'units'));
mas.file = string(filename);
end

function v = localAtt(info, vName, aName)
%LOCALATT Case-insensitive variable-attribute lookup from ncinfo metadata.
v = '';
iv = strcmp({info.Variables.Name}, vName);
A = info.Variables(iv).Attributes;
if isempty(A), return; end
ia = find(strcmpi({A.Name}, aName), 1);
if ~isempty(ia), v = A(ia).Value; end
end
