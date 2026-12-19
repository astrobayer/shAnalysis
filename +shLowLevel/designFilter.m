function [W, info] = designFilter(SigmaC, SigmaS, varargin)
%DESIGNFILTER Build a DDK-class anisotropic filter from user covariances.
%
%   W = shLowLevel.designFilter(SIGMAC, SIGMAS) constructs the Wiener-
%   type decorrelation filter W = (N + Alpha * inv(S))^-1 * N per
%   (order, C/S) block, both degree parities in one block - the same
%   construction as the published DDK filters, but matched to YOUR
%   solution's error information instead of
%   a fixed release. N is the normal (inverse noise covariance) matrix
%   built from the formal sigmas (diagonal) or from a full covariance
%   (Noise=); S is the signal covariance from a Kaula-type degree rule
%   or your own model (Signal= / DegVar=). The result uses the exact
%   block format of shLowLevel.readDDK, so it drops into applyDDK,
%   g.filter/ts.filter("ddk", W = ...) and every downstream tool
%   unchanged. Python-validated: block eigenvalues in (0, 1) for SPD
%   inputs, identity limit for Alpha -> 0, pinned 2 x 2 reference.
%
%   Inputs
%     SigmaC  (nmax+1 x nmax+1) double  formal sigmas of the cosine
%             coefficients, C(n+1, m+1) layout (e.g. g.sigmaC)
%     SigmaS  (nmax+1 x nmax+1) double  same for the sine coefficients
%
%   Options
%     Alpha (1)        regularization weight: larger = stronger
%                      smoothing (DDK1-like), smaller = weaker (DDK7+)
%     KaulaRMS (1e-5)  the Kaula constant K itself: signal RMS per
%                      coefficient K / n^2 (ignored when DegVar or Signal
%                      is given). NOT shAnalysisGrid's Kaula, which is a
%                      multiplier of 1e-5
%     DegVar ([])      (nmax+1 x 1) double  per-coefficient signal
%                      VARIANCE per degree (overrides KaulaRMS)
%     Noise ([])       (P x P) double  full noise covariance in
%                      shLowLevel.shIndex ordering (overrides sigmas)
%     Signal ([])      (P x P) double  full signal covariance, same
%                      ordering (overrides KaulaRMS/DegVar)
%     Idx ([])         shLowLevel.shIndex struct, required with
%                      Noise/Signal
%     Nmin (2)         first filtered degree; below it W passes
%                      through. shSynthesis defaults to 0; pass Nmin
%                      when comparing
%     Name ("designFilter")  stored in W.name
%
%   Outputs
%     W  (1,1) struct  identical layout to shLowLevel.readDDK, fields
%        nmax    (1,1) double  maximum degree the filter covers
%        name    (1,:) char    the filter's label
%        blocks  (1,K) struct  one per (order, cs) block, each with
%                m (1,1 double), cs (1,1 double, 0 for C and 1 for
%                S, as readDDK stores it - applyDDK branches on it),
%                n (1,B double, the degrees) and M (B x B double, the
%                block matrix)
%     info  (1,1) struct  fields
%           alpha      (1,1) double  the regularisation actually used
%           mode       (1,1) string  "diagonal" | "fullcov"
%           gainRange  (1,2) double  min and max eigenvalue over all
%                      blocks of the block matrices M themselves (real:
%                      M is similar to a symmetric matrix)
%
%   Example
%     W = shLowLevel.designFilter(g.sigmaC, g.sigmaS, Alpha = 1);
%     gF = g.applyDDK(W);                % apply like any DDK
%
%   Error identifiers
%     shLowLevel:designFilter:badDegVar
%         DegVar does not have nmax+1 entries (degrees 0..nmax)
%     shLowLevel:designFilter:badSigma
%         a filtered degree has a non-positive or NaN sigma - the Wiener
%         weight would divide by zero, or be NaN
%     shLowLevel:designFilter:idxMiss
%         Idx has no entry for a (n, m, C/S) triple the filter needs
%     shLowLevel:designFilter:needIdx
%         Noise= or Signal= was given without the matching Idx=
%     shLowLevel:designFilter:removedName
%         Kaula was given; it was removed in 11.0.0 (use KaulaRMS). Declared
%         only to raise this, as a prefix of KaulaRMS would otherwise match
%     shLowLevel:designFilter:sizeMismatch
%         SigmaC and SigmaS differ in size
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.1.0).
arguments
    SigmaC double
    SigmaS double
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "designFilter", ["DegVar" "Noise" "Signal" "Idx" "Kaula"], varargin);
data = dataArguments_designFilter(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
if isfield(opts, 'Kaula')
    error('shLowLevel:designFilter:removedName', 'Kaula was removed in 11.0.0; use KaulaRMS.');
end
fullcov = ~isempty(opts.Noise) || ~isempty(opts.Signal);
if fullcov && isempty(opts.Idx)
    error('shLowLevel:designFilter:needIdx', ...
        'Noise=/Signal= require the matching Idx= (shLowLevel.shIndex).');
end
if ~isequal(size(SigmaC), size(SigmaS))
    error('shLowLevel:designFilter:sizeMismatch', ...
        'SigmaC and SigmaS must share the same size.');
end
nmax = size(SigmaC, 1) - 1;
n0 = max(opts.Nmin, 0);
% per-degree signal variance
if ~isempty(opts.DegVar)
    dv = opts.DegVar(:);
    if numel(dv) ~= nmax + 1
        error('shLowLevel:designFilter:badDegVar', ...
            'DegVar must have nmax+1 entries (degrees 0..nmax).');
    end
else
    nn = (0:nmax)';
    dv = (opts.KaulaRMS ./ max(nn, 1).^2).^2;      % per-coefficient variance
end
blocks = struct('m', {}, 'cs', {}, 'n', {}, 'M', {});
evmin = inf; evmax = -inf;
for m = 0:nmax
    for cs = 'cs'
        if cs == 's' && m == 0, continue, end
        nlo = max(n0, m);                       % degrees >= max(m, Nmin)
        if m == 0, nlo = max(nlo, 1); end       % degree 0 never filtered
        nvec = nlo:nmax;
        if isempty(nvec), continue, end
        B = numel(nvec);
        if fullcov
            sel = pickIdx(opts.Idx, nvec, m, cs);
            Nblk = inv(opts.Noise(sel, sel));
            if isempty(opts.Signal)
                Sblk = diag(dv(nvec + 1));
            else
                Sblk = opts.Signal(sel, sel);
            end
        else
            if cs == 'c', sg = diag(SigmaC(nvec + 1, m + 1));
            else, sg = diag(SigmaS(nvec + 1, m + 1)); end
            % ~(> 0), not <= 0: a NaN sigma fails <= 0 as well, and before
            % v5.24.0 it passed here and made the whole block NaN
            if ~all(diag(sg) > 0)
                error('shLowLevel:designFilter:badSigma', ...
                    'All sigmas of filtered degrees must be positive, and none NaN (m = %d).', m);
            end
            Nblk = diag(1 ./ diag(sg).^2);
            Sblk = diag(dv(nvec + 1));
        end
        M = (Nblk + opts.Alpha * inv(Sblk)) \ Nblk;             %#ok<MINV>
        % the gains are the eigenvalues of M itself, real because M is
        % similar to a symmetric matrix; its symmetric part had other
        % eigenvalues in "fullcov" (7.3 % off, numerics review 9.3.1).
        % A diagonal M is its own symmetric part, so "diagonal" is bitwise
        ev = real(eig(M));
        evmin = min(evmin, min(ev)); evmax = max(evmax, max(ev));
        % cs is stored as readDDK stores it, 0 for C and 1 for S: before
        % v5.23.1 it was the char 'c'/'s', which applyDDK's cs == 0 test
        % sent down the S branch, so C was never filtered
        blocks(end+1) = struct('m', m, 'cs', double(cs == 's'), ...
            'n', nvec, 'M', M); %#ok<AGROW>
    end
end
W = struct('nmax', nmax, 'name', char(opts.Name), 'blocks', blocks);
info = struct('alpha', opts.Alpha, ...
    'mode', string(ternary(fullcov, "fullcov", "diagonal")), ...
    'gainRange', [evmin, evmax]);
end

function sel = pickIdx(idx, nvec, m, cs)
% linear indices of (n in nvec, m, cs) in shLowLevel.shIndex ordering
sel = zeros(numel(nvec), 1);
for k = 1:numel(nvec)
    hit = find(idx.n == nvec(k) & idx.m == m & idx.cs == (cs == 's'), 1);
    assert(~isempty(hit), 'shLowLevel:designFilter:idxMiss', ...
        'Idx has no entry for n=%d, m=%d, %s.', nvec(k), m, cs);
    sel(k) = hit;
end
end

function data = dataArguments_designFilter(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.DegVar double = []
    data.Noise double = []
    data.Signal double = []
    data.Idx = []
    data.Kaula
end
end
