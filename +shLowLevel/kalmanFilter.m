function filt = kalmanFilter(model, obs, opts)
%KALMANFILTER Forward Kalman filter for SH series (Kurtenbach/Kvas).
%
%   FILT = shLowLevel.kalmanFilter(MODEL, OBS) runs the forward Kalman
%   filter of Kurtenbach (2012, Sec. 3.3) with the VAR(p) process model
%   from shLowLevel.estimateVAR and one observation record per epoch.
%   Two observation modes, decided per epoch by the fields present:
%     solution  l = x + v, v ~ N(0, R): a (noisy) coefficient-vector
%               solution with its error covariance - e.g. a GFC series
%               with formal sigmas, or a SINEX COVA solution
%     neq       N x = b: an unreduced normal equation - the SINEX NEQ
%               blocks shLowLevel.readSINEX returns (kind = 'NEQ');
%               applied as information-form update, no R needed
%   An empty record is a data gap: prediction only, the state relaxes
%   toward the process prior (zero mean, covariance -> Sigma0).
%
%   Initialization follows Kvas (2019), eqs. (2.90)-(2.92): x0- = 0,
%   P0- = Sigma0 (the stationary process covariance). For Order p > 1
%   the start is the stationary covariance of the companion state,
%   MODEL.SigmaCompanion from estimateVAR; a model without that field
%   starts from kron(I_p, Sigma0), which ignores the lag covariances and
%   is not the stationary prior. With the stationary start the filter
%   followed by shLowLevel.rtsSmoother is IDENTICAL to the joint
%   least-squares adjustment over all epochs (his Sec. 2.3) - unit-tested
%   to machine precision for p = 1 and p = 2. A single update with Phi = 0 is
%   the per-epoch Wiener filter, i.e. the temporal generalization of
%   tvANSFilter (also unit-tested).
%
%   Inputs
%     model  (1 x 1) struct  from shLowLevel.estimateVAR: Phi, Q,
%            Sigma0, order, P, and SigmaCompanion (used for order > 1)
%     obs    (1 x T) struct  per-epoch records with fields
%            l (P x 1 double) and R (P x P double, or P x 1 diagonal)
%            for solution mode, or N (P x P double) and b (P x 1
%            double) for neq mode; leave all fields [] for a gap
%
%   Options
%     StoreCov ("full")  "full" | "matfile" | "diag"   where the
%            predicted and filtered covariances live (rtsSmoother needs
%            them in full):
%            "full"    in RAM, FILT.Pf and FILT.Pp: 2 T (pP)^2 doubles -
%                      n40, p=1, T=365: ~16 GB; keep T or nmax small
%            "matfile" on disk (v7.3 MAT, partial I/O), with the
%                      diagonals FILT.dPf and FILT.dPp in RAM: RAM stays
%                      flat at one (pP)^2 working copy; the file path
%                      is returned in FILT.covFile and is the
%                      CALLER'S to delete - rtsSmoother only reads it.
%                      Same results as "full" to the last bit
%                      (unit-tested); slower by the disk
%            "diag"    only the diagonals FILT.dPf and FILT.dPp
%                      (filter-only runs, e.g. NRT one-pass a la Kvas
%                      Ch. 3; the smoother refuses)
%     Contribution (true)  record diag(K) (solution) / diag(P+ N)
%            (neq): the share of the estimate coming from the DATA
%            rather than the process model - Kurtenbach Sec. 3.3.2
%     QC ("none")  innovation-based quality control per epoch (Kvas
%            2019, Sec. 3.3): the statistic
%              solution  T = d' S^-1 d, d = l - x-, S = P-(1:P,1:P) + R,
%                        dof = P
%              neq       T = u' (N P- N + N)^+ u, u = b - N x-,
%                        dof = rank(N)   (identical to the solution
%                        statistic when N = R^-1; Python-validated)
%            is chi-square(dof) under the null. "flag" records the
%            test only; "reject" additionally treats a failing epoch
%            as a gap (prediction only) so a blunder never enters the
%            state - the recursive filter would otherwise drag it
%            through all later epochs. Off by default: rank(N) costs
%            an SVD per neq epoch
%     QCAlpha (1e-3)  false-alarm level; threshold from
%            shLowLevel.chi2Quantile(1-QCAlpha, dof), the exact
%            quantile 2*gammaincinv(1-QCAlpha, dof/2)
%     Likelihood (false)  record the -2 log likelihood of every epoch's
%            observation given the past (the innovation likelihood), the
%            quantity whose sum is maximised to estimate process-noise
%            scales (shLowLevel.regionalKalman, EstimateQScale). With the
%            predicted state m and covariance P- (physical block):
%              solution  log|S| + d' S^-1 d,  S = P- + R, d = l - m
%              neq       log|I + P- N| + m'N m - 2 m'b
%                        - u' (P-^-1 + N)^-1 u,   u = b - N m
%            The neq term omits log|R| + l'R^-1 l, which the normal
%            equation does not carry and which no model parameter
%            changes; for N = R^-1, b = R^-1 l the two differ by exactly
%            that (tools/dev/validate_regional_adaptive.py CLAIM 1, 1.8e-14). Both
%            are formed through Cholesky factors, never an inverse; the
%            sum over epochs equals the dense Gaussian -2 log likelihood
%            of all observations under the joint process prior (CLAIM 1,
%            3.9e-15, gaps included)
%
%   Outputs
%     filt  (1,1) struct  companion-space filter results. The PHYSICAL
%           state is the first block, xf(1:P, :). Fields
%           xf, xp    (pP x T) double  filtered and predicted states
%           Pf, Pp    (pP x pP x T) double  covariances, StoreCov="full"
%           dPf, dPp  (pP x T) double  their diagonals instead, for
%                     StoreCov="diag" or "matfile"
%           covFile   (1,1) string  path of the v7.3 MAT holding Pf/Pp,
%                     StoreCov="matfile" only, else "" - delete it when
%                     you are done with it
%           B         (pP x pP) double  the companion transition matrix
%                     [Phi_1 ... Phi_p; I 0] (Phi_1 itself for p = 1)
%           contrib   (P x T) double   data share per coefficient, NaN in
%                     gaps
%           gap       (1 x T) logical  which epochs had no data
%           qcStat    (1 x T) double   innovation statistic; NaN when
%                     QC="none" or in a gap
%           qcDof     (1 x T) double   its degrees of freedom
%           qcReject  (1 x T) logical  epochs rejected; always all-false
%                     unless QC="reject"
%           P         (1,1) double  block size
%           order     (1,1) double  the VAR order
%           storeCov  (1,1) string  which of the three layouts above is
%                     filled
%           minus2LogLik (1 x T) double  the -2 log likelihood term of
%                     each epoch (see Likelihood); 0 in a gap or a
%                     rejected epoch, which contribute nothing; [] unless
%                     Likelihood = true
%           negLogLik DEPRECATED since 10.5.0: use minus2LogLik (the
%                     same value); removed in 11.0.0
%
%   Example
%     model = shLowLevel.estimateVAR(X, Order=1);
%     obs = repmat(struct('l',[],'R',[],'N',[],'b',[]), 1, numel(ep));
%     for t = 1:numel(ep)          % fill l/R (or N/b), leave gaps empty
%         obs(t).l = L(:, t);  obs(t).R = sig(:, t).^2;
%     end
%     filt = shLowLevel.kalmanFilter(model, obs);
%
%   Error identifiers
%     shLowLevel:kalmanFilter:ambiguousObs
%         an epoch carries both l/R and N/b - give one observation mode
%         per epoch
%     shLowLevel:kalmanFilter:badR
%         an epoch's R has a NaN or Inf entry or a negative variance on
%         its diagonal
%     shLowLevel:kalmanFilter:notFinite
%         an epoch's l (solution mode) or N or b (neq mode) holds a NaN
%         or Inf; leave a gap epoch's fields empty instead
%     shLowLevel:kalmanFilter:sizeMismatch
%         an epoch's l/R or N/b does not have the state dimension P
%
%   References
%     Kurtenbach, E. (2012), Entwicklung eines Kalman-Filters zur
%       Bestimmung kurzzeitiger Variationen des Erdschwerefeldes aus Daten
%       der Satellitenmission GRACE, DGK C-683, Sec. 3.3.
%     Kvas, A. (2019), Estimation of high-frequency mass variations from
%       satellite data in near real-time, PhD thesis, TU Graz
%       (Verlag der TU Graz 2020, doi:10.3217/978-3-85125-771-7), Secs. 2.2-2.3.
%
%   Numerics pre-validated in Python (tools/dev/validate_kalman.py).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-17, 20:10 UTC.
%   Likelihood: Claude (Opus 5.5), 2026-10-21 (WP8 8i).

arguments
    model (1,1) struct
    obs (1,:) struct
    opts.StoreCov (1,1) string {mustBeMember(opts.StoreCov, ["full","diag","matfile"])} = "full"
    opts.Contribution (1,1) logical = true
    opts.QC (1,1) string {mustBeMember(opts.QC, ["none","flag","reject"])} = "none"
    opts.QCAlpha (1,1) double {mustBeInRange(opts.QCAlpha, 0, 1, "exclusive")} = 1e-3
    opts.Likelihood (1,1) logical = false
end

P = model.P;
p = model.order;
Pc = p * P;
T = numel(obs);

% ---- companion form (Kvas Sec. 2.3.1)
[B, Q, S0] = companionForm(model);

full = opts.StoreCov == "full";
useFile = opts.StoreCov == "matfile";
xf = zeros(Pc, T); xp = zeros(Pc, T);
covFile = "";
if full
    Pf = zeros(Pc, Pc, T); Pp = zeros(Pc, Pc, T);
elseif useFile
    covFile = string(tempname) + ".mat";
    zz = 0; save(covFile, "zz", "-v7.3"); %#ok<USENS>
    mf = matfile(covFile, Writable = true);
    mf.Pf(Pc, Pc, T) = 0;                     % preallocate datasets
    mf.Pp(Pc, Pc, T) = 0;
    dPf = zeros(Pc, T); dPp = zeros(Pc, T);   % diagonals stay in RAM
else
    dPf = zeros(Pc, T); dPp = zeros(Pc, T);
end
contrib = NaN(P, T);
gap = false(1, T);
qcStat = NaN(1, T); qcDof = NaN(1, T); qcReject = false(1, T);
doQC = opts.QC ~= "none";
doLik = opts.Likelihood;
m2ll = [];
if doLik, m2ll = zeros(1, T); end

xPrev = zeros(Pc, 1);
PPrev = S0;
for t = 1:T
    % ---- predict
    xm = B * xPrev;
    Pm = B * PPrev * B.' + Q;
    Pm = (Pm + Pm.') / 2;
    xp(:, t) = xm;
    if full
        Pp(:, :, t) = Pm;
    else
        dPp(:, t) = diag(Pm);
        if useFile, mf.Pp(:, :, t) = Pm; end
    end

    % ---- update
    [xPl, PPl, qc, c, v] = updateEpoch(obs(t), xm, Pm, P, t, opts);
    gap(t) = qc.gap;
    rejected = qc.reject;
    if ~qc.gap
        if doQC
            qcStat(t) = qc.stat;
            qcDof(t) = qc.dof;
        end
        if rejected
            qcReject(t) = true;                        % stored as predicted below
        else
            if doLik, m2ll(t) = v; end
            if opts.Contribution, contrib(:, t) = c; end
        end
    end
    if ~rejected                                       % a rejected epoch keeps Pm as is
        PPl = (PPl + PPl.') / 2;
    end

    % ---- store the epoch
    xf(:, t) = xPl;
    if full
        Pf(:, :, t) = PPl;
    else
        dPf(:, t) = diag(PPl);
        if useFile, mf.Pf(:, :, t) = PPl; end
    end
    xPrev = xPl; PPrev = PPl;
end

filt = struct('xf', xf, 'xp', xp, 'contrib', contrib, 'gap', gap, ...
    'qcStat', qcStat, 'qcDof', qcDof, 'qcReject', qcReject, ...
    'P', P, 'order', p, 'storeCov', opts.StoreCov, 'B', B, ...
    'covFile', covFile, 'negLogLik', m2ll);
if full
    filt.Pf = Pf; filt.Pp = Pp;
else
    filt.dPf = dPf; filt.dPp = dPp;
end
filt.minus2LogLik = m2ll;
end

function [B, Q, S0] = companionForm(model)
%COMPANIONFORM Transition matrix B, process noise Q and start covariance S0
%   of the VAR(p) model in companion space (Kvas Sec. 2.3.1).
P = model.P;
p = model.order;
Pc = p * P;
B = zeros(Pc);
B(1:P, :) = [model.Phi{:}];
if p > 1
    B(P+1:end, 1:(p-1)*P) = eye((p-1)*P);
end
Q = zeros(Pc);
Q(1:P, 1:P) = model.Q;
if p > 1 && isfield(model, 'SigmaCompanion') && ~isempty(model.SigmaCompanion)
    S0 = model.SigmaCompanion;          % stationary companion covariance
else
    S0 = kron(eye(p), model.Sigma0);    % exact stationary init for p = 1
end
end

function [xPl, PPl, qc, c, v] = updateEpoch(o, xm, Pm, P, t, opts)
%UPDATEEPOCH Measurement update of epoch t in the mode its record o carries;
%   an empty record is a gap (qc.gap): the prediction passes through.
hasSol = isfield(o, 'l') && ~isempty(o.l);
hasNeq = isfield(o, 'N') && ~isempty(o.N);
if hasSol && hasNeq
    error('shLowLevel:kalmanFilter:ambiguousObs', ...
        'Epoch %d carries both l/R and N/b - provide one mode per epoch.', t);
end
if hasSol
    [xPl, PPl, qc, c, v] = solutionUpdate(o, xm, Pm, P, t, opts);
elseif hasNeq
    [xPl, PPl, qc, c, v] = neqUpdate(o, xm, Pm, P, t, opts);
else
    xPl = xm; PPl = Pm;                        % prediction only
    qc = struct('stat', NaN, 'dof', NaN, 'reject', false, 'gap', true);
    c = [];
    v = 0;
end
end

function [xPl, PPl, qc, c, v] = solutionUpdate(o, xm, Pm, P, t, opts)
%SOLUTIONUPDATE Gain-form update of epoch t by a solution l = x + v, v ~ N(0, R).
%   A QC-rejected epoch returns the prediction unchanged, qc.reject true.
Pc = numel(xm);
qc = struct('stat', NaN, 'dof', NaN, 'reject', false, 'gap', false);
c = [];
v = 0;
l = o.l(:);
R = o.R;
if isvector(R), R = diag(R); end
if numel(l) ~= P || ~isequal(size(R), [P P])
    error('shLowLevel:kalmanFilter:sizeMismatch', ...
        'Epoch %d: l must be P x 1 and R P x P (or P x 1), P = %d.', t, P);
end
if ~all(isfinite(R), 'all') || any(diag(R) < 0)
    error('shLowLevel:kalmanFilter:badR', ...
        ['Epoch %d: R must be finite with non-negative variances ' ...
         '(min diagonal %g).'], t, min(diag(R)));
end
if ~all(isfinite(l))
    error('shLowLevel:kalmanFilter:notFinite', ...
        'Epoch %d: l holds NaN or Inf - leave a gap epoch empty.', t);
end
if opts.QC ~= "none"
    d = l - xm(1:P);
    S = Pm(1:P, 1:P) + R;
    qc.stat = d.' * (S \ d);
    qc.dof = P;
    if opts.QC == "reject" && ...
            qc.stat > shLowLevel.chi2Quantile(1 - opts.QCAlpha, P)
        qc.reject = true;
        xPl = xm; PPl = Pm;
        return
    end
end
if opts.Likelihood
    v = solutionTerm(Pm(1:P, 1:P), R, l - xm(1:P));
end
% observation touches the first block only: H = [I 0 ... 0]
PmH = Pm(:, 1:P);                              % Pm * H'
K = PmH / ((Pm(1:P, 1:P) + R).');              % gain, no inverse
xPl = xm + K * (l - xm(1:P));
% Joseph-stabilized update (v3.22): identical to (I-KH)Pm in
% exact arithmetic, but immune to the (I-K)Pm cancellation when
% R is small against the prior - the strong-daily-data regime.
% Measured (tools/dev/validate_kalman_qc.py J2, 50-digit ref):
% standard 1.3e-6 relative error, Joseph 1.9e-13.
IKH = eye(Pc);
IKH(:, 1:P) = IKH(:, 1:P) - K;
PPl = IKH * Pm * IKH.' + K * R * K.';
if opts.Contribution
    c = diag(K(1:P, :));
end
end

function [xPl, PPl, qc, c, v] = neqUpdate(o, xm, Pm, P, t, opts)
%NEQUPDATE Information-form update of epoch t by a normal equation N x = b.
%   A QC-rejected epoch returns the prediction unchanged, qc.reject true.
Pc = numel(xm);
qc = struct('stat', NaN, 'dof', NaN, 'reject', false, 'gap', false);
c = [];
v = 0;
if ~isequal(size(o.N), [P P]) || numel(o.b) ~= P
    error('shLowLevel:kalmanFilter:sizeMismatch', ...
        'Epoch %d: N must be P x P and b P x 1, P = %d.', t, P);
end
if ~all(isfinite(o.N), 'all') || ~all(isfinite(o.b))
    error('shLowLevel:kalmanFilter:notFinite', ...
        'Epoch %d: N or b holds NaN or Inf - leave a gap epoch empty.', t);
end
if opts.QC ~= "none"
    u = o.b(:) - o.N * xm(1:P);
    W = o.N * Pm(1:P, 1:P) * o.N + o.N;
    qc.stat = u.' * lsqminnorm((W + W.') / 2, u);
    qc.dof = rank(o.N);
    if opts.QC == "reject" && ...
            qc.stat > shLowLevel.chi2Quantile(1 - opts.QCAlpha, qc.dof)
        qc.reject = true;
        xPl = xm; PPl = Pm;
        return
    end
end
if opts.Likelihood
    v = neqTerm(Pm(1:P, 1:P), o.N, o.b(:), xm(1:P));
end
Nc = zeros(Pc); Nc(1:P, 1:P) = o.N;            % embed in companion space
bc = zeros(Pc, 1); bc(1:P) = o.b(:);
Jm = inv(Pm);                                  % information form
PPl = inv(Jm + Nc);
xPl = PPl * (Jm * xm + bc); %#ok<MINV>
if opts.Contribution
    c = diag(PPl(1:P, 1:P) * o.N);
end
end

function v = solutionTerm(Pm, R, d)
% log|S| + d' S^-1 d, S = Pm + R, through the Cholesky factor of S.
[Ls, flag] = chol((Pm + R + (Pm + R).') / 2, 'lower');
if flag ~= 0
    v = NaN;
    return
end
z = Ls \ d;
v = 2 * sum(log(diag(Ls))) + z.' * z;
end

function v = neqTerm(Pm, N, b, m)
% log|I + Pm N| + m'N m - 2 m'b - u'(Pm^-1 + N)^-1 u, u = b - N m, with
% Pm = L L': log|I + L'N L| and u' L (I + L'N L)^-1 L' u.
[L, flag] = chol((Pm + Pm.') / 2, 'lower');
if flag ~= 0
    v = NaN;
    return
end
M = eye(size(Pm, 1)) + L.' * N * L;
[Lm, flag] = chol((M + M.') / 2, 'lower');
if flag ~= 0
    v = NaN;
    return
end
u = b - N * m;
z = Lm \ (L.' * u);
v = 2 * sum(log(diag(Lm))) + m.' * N * m - 2 * (m.' * b) - z.' * z;
end
