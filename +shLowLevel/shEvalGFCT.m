function [Ct, St] = shEvalGFCT(model, epoch)
%SHEVALGFCT Evaluate time-variable Stokes coefficients at a given epoch.
%
%   [CT, ST] = SHEVALGFCT(MODEL, EPOCH) reconstructs
%       C(t) = C0 + trnd*(t-t0) + sum_k [acos_k*cos(2*pi*(t-t0)/p_k) ...
%                                         + asin_k*sin(2*pi*(t-t0)/p_k)]
%   (and analogously for S) from MODEL.C / MODEL.S (constant part) and
%   MODEL.variableTerms (from SHREADGFC), at EPOCH (same units/convention
%   as the t0 values in the file -- typically decimal years).
%
%   PERIODS: each 'acos'/'asin' term uses its own period p_k
%   (MODEL.variableTerms(k).period, same units as t0/epoch); a term the
%   file gives no period for is treated as ANNUAL (p_k = 1). Terms under
%   any other tag are skipped with an unknownType warning. Verify against the model's own
%   documentation before using for production results.
%
%   If MODEL.variableTerms is empty (static gfc file), returns MODEL.C,
%   MODEL.S unchanged (EPOCH is ignored, with a warning).
%
%   ICGEM format 2.0 (header 'format icgem2.0') is fully supported (v2.1):
%   piecewise gfct validity intervals, per-term [t0, t1) activity windows
%   and explicit periods on acos/asin lines; epochs in yyyymmdd(.hhmm)
%   are converted to decimal years (shLowLevel.icgemDate2Year). For 1.0 files
%   the pre-v2.1 behavior is preserved bit-for-bit when epochs are given
%   as decimal years; yyyymmdd epochs are now converted, and an 8-column
%   acos/asin line is read as EIGEN-style 'period in the last column'.
%
%   Inputs
%     model  (1,1) struct  as shLowLevel.shReadGFC returns it; the fields
%            read here are
%            C, S   (nmax+1 x nmax+1) double  the constant part,
%                   C(n+1,m+1)
%            variableTerms  (1,:) struct array  the time-variable terms,
%                   fields type ('gfct'/'trnd'/'acos'/'asin'), n, m, C,
%                   S, t0, t1 (epochs [decimal years]; NaN when absent)
%                   and period ([yr]; NaN = annual); empty for a static
%                   model
%     epoch  (1,1) double  evaluation epoch [decimal years], the time
%            scale of t0 and t1
%
%   Outputs
%     Ct  (nmax+1 x nmax+1) double  cosine coefficients at the epoch
%     St  (nmax+1 x nmax+1) double  sine coefficients at the epoch
%
%   Error identifiers
%     shLowLevel:shEvalGFCT:staticModel
%         warning: MODEL carries no time-variable terms, so the static
%         field is returned unchanged
%     shLowLevel:shEvalGFCT:epochOutside
%         the requested epoch lies outside every gfct validity interval
%     shLowLevel:shEvalGFCT:unknownType
%         a variable-term type in the file is not recognised
%
%   Claude (Sonnet 4.6), 2026-07-11; ICGEM 2.0 support:
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    model (1,1) struct
    epoch (1,1) double {mustBeReal}
end

Ct = model.C;
St = model.S;

if isempty(model.variableTerms)
    warning('shLowLevel:shEvalGFCT:staticModel', ...
        'MODEL has no time-variable terms (static gfc file) -- returning constant C, S.');
    return;
end

vt = model.variableTerms;
isV2 = any(strcmp({vt.type}, 'gfct'));

if isV2
    % ---- ICGEM 2.0: piecewise-defined coefficients. For each (n,m) the
    % gfct piece whose validity interval [t0, t1) contains EPOCH is the
    % constant part; trnd/acos/asin terms apply only while EPOCH lies in
    % their own interval, referenced to their own t0. Requesting an epoch
    % outside every piece raises shLowLevel:shEvalGFCT:epochOutside.
    % Per (n,m) key the FIRST piece in file order whose [t0, t1) holds
    % EPOCH is taken, found in one pass over all pieces with
    % accumarray(@min) over the piece indices.
    isP = strcmp({vt.type}, 'gfct');
    pcs = vt(isP);
    pn = [pcs.n]'; pm = [pcs.m]';
    [keys, ~, g] = unique([pn, pm], 'rows');
    inIv = epoch >= [pcs.t0]' & epoch < [pcs.t1]';
    idxIn = reshape(find(inIv), [], 1);          % a column, even for 1 piece
    first = accumarray(g(idxIn), idxIn, [size(keys, 1), 1], @min, 0);
    if any(first == 0)
        q = find(first == 0, 1);
        error('shLowLevel:shEvalGFCT:epochOutside', ...
            ['Epoch %.4f lies outside every gfct validity interval ' ...
             'for (n=%d, m=%d).'], epoch, keys(q,1), keys(q,2));
    end
    pC = [pcs.C]'; pS = [pcs.S]';
    for q = 1:numel(first)
        k = first(q);
        Ct(pn(k)+1, pm(k)+1) = pC(k);
        St(pn(k)+1, pm(k)+1) = pS(k);
    end
end

for k = 1:numel(vt)
    t = vt(k);
    n = t.n; m = t.m;
    if strcmp(t.type, 'gfct'), continue; end
    if isV2 && ~(epoch >= t.t0 && epoch < t.t1)
        continue;                                % term inactive at EPOCH
    end
    dt = epoch - t.t0;
    period = t.period;
    if isnan(period), period = 1.0; end
    switch t.type
        case 'trnd'
            Ct(n+1,m+1) = Ct(n+1,m+1) + t.C * dt;
            St(n+1,m+1) = St(n+1,m+1) + t.S * dt;
        case 'acos'
            Ct(n+1,m+1) = Ct(n+1,m+1) + t.C * cos(2*pi*dt/period);
            St(n+1,m+1) = St(n+1,m+1) + t.S * cos(2*pi*dt/period);
        case 'asin'
            Ct(n+1,m+1) = Ct(n+1,m+1) + t.C * sin(2*pi*dt/period);
            St(n+1,m+1) = St(n+1,m+1) + t.S * sin(2*pi*dt/period);
        otherwise
            warning('shLowLevel:shEvalGFCT:unknownType', ...
                'Unrecognized variable term type ''%s'' at n=%d, m=%d -- skipped.', ...
                t.type, n, m);
    end
end

end
