function c = retryOptions(opts)
%RETRYOPTIONS The retry options a caller gave, as name-value pairs.
%
%   Package-private: called by shLowLevel.downloadData and by the private
%   fetchDDK, fetchGravIS, fetchICGEM, fetchITSG, fetchLoveNumbers,
%   fetchMascon and fetchTN.
%
%   C = retryOptions(OPTS) is a cell row of the name-value pairs of the
%   fields MaxTries and BaseDelay that the options struct OPTS holds, in
%   that order, for webFetch and httpFetch; an option not given is not
%   forwarded, so httpFetch's own default is the only one. {} when OPTS
%   holds neither.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
c = {};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm)
        c = [c, {char(nm), opts.(nm)}]; %#ok<AGROW>
    end
end
end
