function writeSidecar(target, extra)
%WRITESIDECAR Write the provenance JSON sidecar <target>.provenance.json.
%
%   Package-private: called by shLowLevel.writeGFC, shLowLevel.writeGrid
%   and shLowLevel.writeFrames.
%
%   writeSidecar(TARGET, EXTRA) writes the toolbox name, version, date and
%   provenance, the creation time, the MATLAB version and platform and
%   TARGET, then every field of the struct EXTRA, as pretty-printed JSON
%   to TARGET + ".provenance.json" (the sidecar of v2.7.0).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
v = shLowLevel.version();
p = struct('tool', sprintf('%s %s (%s)', v.Name, v.Version, v.Date), ...
    'provenance', v.Provenance, ...
    'created', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), ...
    'matlab', sprintf('%s / %s', version, computer), ...
    'file', char(target));
fn = fieldnames(extra);
for k = 1:numel(fn), p.(fn{k}) = extra.(fn{k}); end
fid = fopen(char(string(target) + ".provenance.json"), 'w');
fprintf(fid, '%s\n', jsonencode(p, 'PrettyPrint', true));
fclose(fid);
end
