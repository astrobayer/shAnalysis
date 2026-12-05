function out = neqConvert(snx, opts)
%NEQCONVERT Bring a SINEX solution or normal equation to another GM, R or tide system.
%
%   OUT = shLowLevel.neqConvert(SNX, GM = GM2, R = R2) rescales a solution
%   read by shLowLevel.readSINEX to the reference constants GM2 and R2:
%   the same potential V = GM/r sum (R/r)^n Y_n C holds with
%       C2 = s_n C1,   s_n = (GM1/GM2) (R1/R2)^n,
%   so with D = diag(s) a normal equation becomes N2 = D^-1 N1 D^-1
%   (its b = N x moves with it), a covariance C2 = D C1 D, and the
%   estimates and sigmas x2 = D x1, sig2 = D sig1.
%
%   OUT = shLowLevel.neqConvert(SNX, TideSystem = T, PermanentTide = DC)
%   moves the solution between "tide_free" and "zero_tide": only C20
%   changes, by the permanent part of the degree-2 zonal tide,
%       C20(zero_tide) = C20(tide_free) + DC.
%   A shift of x leaves N and a covariance unchanged. DC has no default:
%   it depends on the Love number k20 the convention uses - about
%   -4.173e-9 from the EGM96 C20 pair the IERS Conventions (2003) ch. 6
%   quote, about -4.20e-9 from A0 H0 k20 with k20 = 0.30190 - and the
%   right value is the one the providers used. GM and R are converted
%   first, then the tide; the order changes the result by about 1e-16
%   of C20.
%
%   Two analysis centres' monthly normal equations can describe one field
%   in two conventions: GFZ RL06.3 and ITSG operational n96 of 2019-04
%   differ in R (6378136.46 against 6378136.3 m) and in the tide system
%   (tide_free against zero_tide). Combined as they are, C20 is off by
%   the permanent tide - over 1000 formal sigmas - and leaks into the
%   coefficients N correlates with it; shLowLevel.kalmanChain therefore
%   refuses a mix unless told to convert (Conventions = "convert").
%   Validated in tools/dev/validate_neq_conventions.py.
%
%   Inputs
%     snx   (1,1) struct  as returned by shLowLevel.readSINEX: n, m, cs,
%           x, sig, M, kind, GM, R, tideSystem
%
%   Options
%     GM (NaN)  target GM [m^3/s^2]; NaN keeps the solution's
%     R (NaN)   target reference radius [m]; NaN keeps the solution's
%     TideSystem ("")  target tide system: "" keeps it | "tide_free" |
%           "zero_tide"
%     PermanentTide (NaN)  C20(zero_tide) - C20(tide_free), required when
%           the tide system changes
%
%   Outputs
%     out   (1,1) struct  SNX with x, sig, M, GM, R and tideSystem
%           converted - and sigma, the name readSINEX's Only="estimate"
%           path also gives the sigmas, where SNX has it; n, m, cs, kind,
%           epoch and stats unchanged
%
%   Example
%     a = shLowLevel.readSINEX(gfzFile, Index = idx);
%     b = shLowLevel.readSINEX(itsgFile, Index = idx);
%     a = shLowLevel.neqConvert(a, GM = b.GM, R = b.R, ...
%         TideSystem = b.tideSystem, PermanentTide = -4.1736e-9);
%     x = shLowLevel.neqCombine([a, b]);
%
%   See also shLowLevel.readSINEX, shLowLevel.neqCombine,
%   shLowLevel.kalmanChain.
%
%   Error identifiers
%     shLowLevel:neqConvert:badInput
%         SNX lacks a field neqConvert reads (n, m, cs, x, sig, M, kind,
%         GM, R, tideSystem)
%     shLowLevel:neqConvert:unknownSource
%         a conversion of GM, R or the tide system was asked, but the
%         solution does not state its own (NaN, or "unknown")
%     shLowLevel:neqConvert:badTide
%         a tide system other than "tide_free" or "zero_tide" on either
%         side of a tide conversion
%     shLowLevel:neqConvert:noPermanentTide
%         the tide system changes and PermanentTide is not a finite number
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-19 (WP9 9e).

arguments
    snx (1,1) struct
    opts.GM (1,1) double = NaN
    opts.R (1,1) double = NaN
    opts.TideSystem (1,1) string = ""
    opts.PermanentTide (1,1) double = NaN
end
need = ["n", "m", "cs", "x", "sig", "M", "kind", "GM", "R", "tideSystem"];
miss = need(~isfield(snx, need));
if ~isempty(miss)
    error('shLowLevel:neqConvert:badInput', ...
        'SNX lacks the field(s) %s - pass a shLowLevel.readSINEX result.', ...
        strjoin(miss, ', '));
end
out = snx;
% ---- GM and R
if isfinite(opts.GM) || isfinite(opts.R)
    out = rescaleConstants(snx, out, opts.GM, opts.R);
end
% ---- tide system (after GM and R: DC is a coefficient of the target)
t2 = lower(opts.TideSystem);
if t2 ~= "" && t2 ~= string(snx.tideSystem)
    out = shiftTide(snx, out, t2, opts.PermanentTide);
end
end

% ---------------------------------------------------------------- local
function out = rescaleConstants(snx, out, gm2, r2)
%RESCALECONSTANTS x, sig (and sigma) and M of OUT rescaled from SNX's GM and R to gm2
%   and r2; a NaN target keeps the solution's own value.
if (isfinite(gm2) && ~isfinite(snx.GM)) || (isfinite(r2) && ~isfinite(snx.R))
    error('shLowLevel:neqConvert:unknownSource', ...
        ['The solution states no GM or R (GM %g, R %g), so there is ' ...
         'nothing to convert from.'], snx.GM, snx.R);
end
if ~isfinite(gm2), gm2 = snx.GM; end
if ~isfinite(r2), r2 = snx.R; end
s = (snx.GM / gm2) * (snx.R / r2) .^ snx.n(:);
out.x = s .* snx.x(:);
out.sig = s .* snx.sig(:);
if isfield(snx, 'sigma'), out.sigma = s .* snx.sigma(:); end
if ~isempty(snx.M)
    if strcmp(snx.kind, 'NEQ')
        out.M = snx.M ./ (s * s.');
    else
        out.M = snx.M .* (s * s.');
    end
end
out.GM = gm2; out.R = r2;
end

function out = shiftTide(snx, out, t2, permanentTide)
%SHIFTTIDE C20 of OUT moved from SNX's tide system to t2 by the permanent tide.
t1 = lower(string(snx.tideSystem));
if t1 == "unknown" || t1 == ""
    error('shLowLevel:neqConvert:unknownSource', ...
        'The solution states no tide system, so there is nothing to convert from.');
end
ok = ["tide_free", "zero_tide"];
if ~any(t1 == ok) || ~any(t2 == ok)
    error('shLowLevel:neqConvert:badTide', ...
        ['Only "tide_free" and "zero_tide" convert into each other ' ...
         '(from "%s" to "%s").'], t1, t2);
end
if ~isfinite(permanentTide)
    error('shLowLevel:neqConvert:noPermanentTide', ...
        ['Converting %s to %s needs PermanentTide = C20(zero_tide) - ' ...
         'C20(tide_free), the value the providers used.'], t1, t2);
end
dC = permanentTide;
if t1 == "zero_tide", dC = -dC; end
k20 = find(snx.n == 2 & snx.m == 0 & snx.cs == 0, 1);
if ~isempty(k20)
    out.x(k20) = out.x(k20) + dC;
end
out.tideSystem = t2;
end
