function [T, info] = listITSG(opts)
%LISTITSG The ITSG releases and product folders on the TU Graz server.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   T  idx, release, product ("monthly" | "daily" | "static" | "sinex" |
%      "background"), nmax, url. "sinex" is one row per degree folder
%      of normals_SINEX (monthly_n96, monthly_n120: v12.1.1), "background"
%      the folder monthly_background (v12.1.0), nmax NaN.
%   BaseURL may be a local mirror folder, walked instead of scraped.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.0.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0); the SINEX degree folders 2026-12-09
%   (v12.1.1).
arguments
    opts.BaseURL (1,1) string = "https://ftp.tugraz.at/pub/ITSG/GRACE"
    opts.Timeout (1,1) double = 30
end
base = opts.BaseURL;
local = isfolder(base);
rows = {};
if local
    d = dir(char(base));
    rel = string({d([d.isdir]).name});
    rel = rel(startsWith(rel, "ITSG-Grace"));
else
    rel = hrefDirs(base + "/", opts.Timeout);
    rel = rel(startsWith(rel, "ITSG-Grace"));
end
for r = rel
    sub = subDirs(base, r, local, opts.Timeout);
    if any(sub == "monthly")
        mv = subDirs(base, r + "/monthly", local, opts.Timeout);
        for v = mv(startsWith(mv, "monthly_n"))
            nm = double(string(extractAfter(v, "monthly_n")));
            if isfinite(nm)
                rows(end+1, :) = {r, "monthly", nm, ...
                    join([base, r, "monthly", v], "/")}; %#ok<AGROW>
            end
        end
        if any(mv == "normals_SINEX")
            sv = subDirs(base, r + "/monthly/normals_SINEX", local, opts.Timeout);
            for v = sv(startsWith(sv, "monthly_n"))
                nm = double(string(extractAfter(v, "monthly_n")));
                if isfinite(nm)
                    rows(end+1, :) = {r, "sinex", nm, ...
                        join([base, r, "monthly", "normals_SINEX", v], "/")}; %#ok<AGROW>
                end
            end
        end
        if any(mv == "monthly_background")
            rows(end+1, :) = {r, "background", NaN, ...
                join([base, r, "monthly", "monthly_background"], "/")}; %#ok<AGROW>
        end
    end
    if any(sub == "daily_kalman")
        rows(end+1, :) = {r, "daily", NaN, ...
            join([base, r, "daily_kalman"], "/")}; %#ok<AGROW>
    end
    if any(sub == "static")
        rows(end+1, :) = {r, "static", NaN, ...
            join([base, r, "static"], "/")}; %#ok<AGROW>
    end
end
if isempty(rows)
    error('shLowLevel:downloadData:noITSGRelease', 'No ITSG releases found under %s.', base);
end
K = size(rows, 1);
T = table((1:K)', string(rows(:, 1)), string(rows(:, 2)), ...
    cell2mat(rows(:, 3)), string(rows(:, 4)), ...
    'VariableNames', {'idx', 'release', 'product', 'nmax', 'url'});
info = struct('source', base, 'nReleases', numel(rel));
end

function out = subDirs(base, rel, local, timeout)
if local
    d = dir(fullfile(char(base), char(strrep(rel, "/", filesep))));
    out = string({d([d.isdir]).name});
    out = out(~startsWith(out, "."));
else
    out = hrefDirs(base + "/" + rel + "/", timeout);
end
end

function names = hrefDirs(url, timeout)
html = "";
for wfTry = 1:4
    try
        html = webread(url, weboptions('Timeout', timeout)); %#ok<*AGROW>
        break
    catch wfME
        if wfTry == 4, rethrow(wfME); end
        pause(httpRetryDelay(wfTry, NaN));
    end
end
tok = regexp(html, 'href="([^"/?][^"?]*)/"', 'tokens');
names = string(cellfun(@(t) t{1}, tok, 'UniformOutput', false));
names = unique(names, 'stable');
end
