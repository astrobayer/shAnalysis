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
%   holds neither. An empty field is not given (the options engine gives every
%   option, empty where the caller gave none; 14.0.0).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
c = {};
for nm = ["MaxTries", "BaseDelay", "FileID", "ShowOnScreen"]   % R8: the messages' sink
    if isfield(opts, nm) && ~isempty(opts.(nm))   % 14.0.0: the engine gives every option
        c = [c, {char(nm), opts.(nm)}]; %#ok<AGROW>
    end
end
end
