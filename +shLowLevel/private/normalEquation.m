function [N, b, ltpl, nobs, form] = normalEquation(e)
%NORMALEQUATION N, b, l'Pl and nobs of a normal-equation struct in either form.
%
%   Package-private: called by shLowLevel.neqCombine, neqAddCoefficients
%   and regionalNEQ, which raise their own errors from FORM.
%
%   [N, B, LTPL, NOBS, FORM] = normalEquation(E) reads one normal
%   equation N x = b from the struct E:
%     - a shLowLevel.readSINEX result of kind 'NEQ' with a non-empty M
%       (and a field x) wins: N = M, B = M x, LTPL = stats.wsos and
%       NOBS = stats.nobs; FORM is "sinex";
%     - otherwise non-empty fields N and b: N = E.N, B = E.b(:), LTPL =
%       E.ltpl and NOBS = E.nobs; FORM is "Nb";
%     - otherwise a non-empty M without kind 'NEQ' (a covariance, kind
%       'COVA') is never read as a normal matrix: FORM is "notNEQ";
%     - otherwise FORM is "none".
%   LTPL and NOBS are each NaN when absent or empty, each read on its
%   own. N and B are [] for "notNEQ" and "none". Nothing is checked
%   beyond that: sizes and finiteness are the caller's.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.7.0).
N = [];
b = [];
ltpl = NaN;
nobs = NaN;
hasM = isfield(e, 'M') && ~isempty(e.M);
if hasM && isfield(e, 'kind') && strcmp(e.kind, 'NEQ') && isfield(e, 'x')
    N = e.M;
    b = e.M * e.x(:);
    st = struct([]);
    if isfield(e, 'stats'), st = e.stats; end
    if ~isempty(st)
        ltpl = fieldOrNaN(st, 'wsos');
        nobs = fieldOrNaN(st, 'nobs');
    end
    form = "sinex";
elseif isfield(e, 'N') && isfield(e, 'b') && ~isempty(e.N) && ~isempty(e.b)
    N = e.N;
    b = e.b(:);
    ltpl = fieldOrNaN(e, 'ltpl');
    nobs = fieldOrNaN(e, 'nobs');
    form = "Nb";
elseif hasM && ~(isfield(e, 'kind') && strcmp(e.kind, 'NEQ'))
    form = "notNEQ";
else
    form = "none";
end
end

function v = fieldOrNaN(s, name)
%FIELDORNAN s.(name), or NaN when the field is absent or empty.
v = NaN;
if isfield(s, name) && ~isempty(s.(name)), v = s.(name); end
end
