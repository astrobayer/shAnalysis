function w = httpRetryDelay(attempt, retryAfter, opts)
%HTTPRETRYDELAY Wait before retry ATTEMPT: Retry-After if given, else backoff.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   w = min(retryAfter, MaxDelay) when retryAfter is finite, else
%   BaseDelay 2^(attempt-1) (1 + Jitter rand), capped at MaxDelay.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.9).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    attempt (1,1) double {mustBeInteger, mustBePositive}
    retryAfter (1,1) double
    opts.BaseDelay (1,1) double {mustBePositive} = 2
    opts.MaxDelay (1,1) double {mustBePositive} = 60
    opts.Jitter (1,1) double {mustBeNonnegative} = 0.25
end
if isfinite(retryAfter) && retryAfter >= 0
    w = min(retryAfter, opts.MaxDelay);
    return
end
w = opts.BaseDelay * 2^(attempt - 1);
w = w * (1 + opts.Jitter * rand());
w = min(w, opts.MaxDelay);
end
