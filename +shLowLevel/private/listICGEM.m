function [T, info] = listICGEM(opts)
%LISTICGEM The ICGEM catalogues: static models, temporal series, a series' files.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   Type "static" | "temporal"; Series = a catalogue path lists that
%   series' files; Source = a local HTML file instead of the live page.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4.1).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    opts.Type (1,1) string {mustBeMember(opts.Type, ["static","temporal"])} = "static"
    opts.Series (1,1) string = ""
    opts.Source (1,1) string = ""
    opts.Timeout (1,1) double = 60
end
base = "https://icgem.gfz.de";
listFiles = strlength(opts.Series) > 0;
if strlength(opts.Source) > 0
    html = fileread(opts.Source);
    src = opts.Source;
else
    page = base + "/tom_longtime";
    if opts.Type == "temporal", page = base + "/sl/temporal"; end
    if listFiles
        page = base + "/sp/" + strrep(opts.Series, " ", "%20");
    end
    html = "";
    for wfTry = 1:4
        try
            html = webread(page, weboptions('Timeout', opts.Timeout, ...
                'ContentType', 'text', 'CharacterEncoding', 'UTF-8'));
            break
        catch wfME
            if wfTry == 4, rethrow(wfME); end
            pause(httpRetryDelay(wfTry, NaN));
        end
    end
    src = page;
end
info = struct('source', src, 'retrieved', datetime('now'), 'note', "");
if opts.Type == "static"
    rows = regexp(html, '<tr[^>]*>(.*?)</tr>', 'tokens');
    name = strings(0, 1); year = zeros(0, 1); degree = strings(0, 1);
    data = strings(0, 1); url = strings(0, 1);
    for k = 1:numel(rows)
        cells = regexp(rows{k}{1}, '<td[^>]*>(.*?)</td>', 'tokens');
        if numel(cells) < 8, continue; end
        u = regexp(rows{k}{1}, '(/getmodel/gfc/[^"]+\.gfc)', 'tokens', 'once');
        if isempty(u), continue; end
        clean = @(c) strtrim(regexprep(regexprep(c, '<[^>]+>', ' '), '\s+', ' '));
        name(end+1, 1) = string(clean(cells{3}{1})); %#ok<AGROW>
        year(end+1, 1) = str2double(clean(cells{4}{1})); %#ok<AGROW>
        degree(end+1, 1) = string(clean(cells{5}{1})); %#ok<AGROW>
        data(end+1, 1) = string(clean(cells{6}{1})); %#ok<AGROW>
        url(end+1, 1) = base + string(u{1}); %#ok<AGROW>
    end
    assert(~isempty(name), 'shLowLevel:downloadData:parseFailed', ...
        'No models parsed from %s - page layout may have changed.', src);
    T = table((1:numel(name))', name, year, degree, data, url, ...
        'VariableNames', {'idx', 'name', 'year', 'degree', 'data', 'url'});
elseif listFiles
    % individual files of ONE series page: /getseries/<path>/<file>
    m = regexp(html, 'href="(/getseries/[^"]+\.(?:gfc|gz))"', 'tokens');
    name = strings(0, 1); url = strings(0, 1); seen = strings(0, 1);
    for k = 1:numel(m)
        r = string(m{k}{1});
        if any(seen == r), continue; end
        seen(end+1, 1) = r; %#ok<AGROW>
        parts = split(r, "/");
        name(end+1, 1) = parts(end); %#ok<AGROW>
        url(end+1, 1) = base + strrep(r, " ", "%20"); %#ok<AGROW>
    end
    assert(~isempty(name), 'shLowLevel:downloadData:noSeriesFiles', ...
        ['No files parsed from %s - check the Series path against ' ...
         'the temporal catalogue (T.path).'], src);
    T = table((1:numel(name))', name, url, ...
        'VariableNames', {'idx', 'name', 'url'});
    info.note = "Single files download directly (websave on T.url).";
else
    % full temporal catalogue: every series page linked as /sp/<path>.
    % NOTE: no nested capture groups - MATLAB's regexp returns tokens
    % for the OUTERMOST parentheses only (documented behavior, unlike
    % PCRE; caused an index crash in v2.4.1). One flat group.
    m = regexp(html, 'href="/sp/([^"]+)"', 'tokens');
    grp = strings(0, 1); ctr = strings(0, 1); ser = strings(0, 1);
    pth = strings(0, 1); url = strings(0, 1); zp = strings(0, 1);
    seen = strings(0, 1);
    for k = 1:numel(m)
        pk = strrep(string(m{k}{1}), "&amp;", "&");
        if any(seen == pk), continue; end
        seen(end+1, 1) = pk; %#ok<AGROW>
        segs = split(pk, "/");
        segs = segs(strlength(segs) > 0);
        if numel(segs) < 2, continue; end
        grp(end+1, 1) = segs(1); %#ok<AGROW>
        if numel(segs) >= 3
            ctr(end+1, 1) = segs(2); %#ok<AGROW>
            ser(end+1, 1) = join(segs(3:end), "/"); %#ok<AGROW>
        else
            % two-level groups (02_COST-G_, 04_SLR_): center from group
            ctr(end+1, 1) = regexprep(segs(1), '^[\d_]+|[\d_]+$', ''); %#ok<AGROW>
            ser(end+1, 1) = segs(2); %#ok<AGROW>
        end
        pth(end+1, 1) = pk; %#ok<AGROW>
        enc = strrep(pk, " ", "%20");
        url(end+1, 1) = base + "/sp/" + enc; %#ok<AGROW>
        zp(end+1, 1) = base + "/getseries/" + enc; %#ok<AGROW>
    end
    assert(~isempty(grp), 'shLowLevel:downloadData:parseFailed', ...
        'No series parsed from %s - page layout may have changed.', src);
    T = table((1:numel(grp))', grp, ctr, ser, pth, url, zp, 'VariableNames', ...
        {'idx', 'group', 'center', 'series', 'path', 'url', 'zip'});
    info.note = ['Full temporal catalogue from the series-page links. ' ...
        'zip = whole-series download (hundreds of MB); pass a path ' ...
        'into Series= to list single files. For ITSG monthlies ' ...
        'use shLowLevel.downloadData("itsg", YEARS).'];
end
end
